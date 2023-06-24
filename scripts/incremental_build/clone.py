# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
import argparse
import dataclasses
import functools
import logging
import os
import random
import re
import shutil
import uuid
from pathlib import Path
from string import Template
from typing import Callable, Generator
from typing import NewType
from typing import Optional
from typing import TextIO

import cuj
import util
from cuj import CujGroup
from cuj import CujStep
from cuj import src

_ALLOWLISTS = 'build/soong/android/allowlists/allowlists.go'

ModuleType = NewType('ModuleType', str)
ModuleName = NewType('ModuleName', str)


@dataclasses.dataclass
class GoListLocator:
  """
  For the lines representing some GO source file, the window `[begin, end)`
  would be the source code that defines a Go `[]string`
  """
  lines: list[str]
  begin: int = -1
  end: int = -1
  left_pad: str = ''

  def __contains__(self, item: str) -> bool:
    quoted = f'"{item}"'
    for i in range(self.begin, self.end):
      if quoted in self.lines[i]:
        return True
    return False

  def prepend(self, items: list[str]):
    clones = [f'{self.left_pad}"{module}",\n' for module in items]
    self.lines = self.lines[0:self.begin] + clones + self.lines[self.begin:]
    self.end += len(items)

  def locate(self, listname: str):
    start = re.compile(r'^\s*{l}\s=\s*\[]string\{{\s*$'.format(l=listname))
    self.begin = -1
    for i, line in enumerate(self.lines):
      if self.begin == -1:
        if start.match(line):
          self.begin = i + 1
      else:
        if line.strip() == '}':
          self.end = i
          return
        else:
          real_item = line.lstrip(' \t')
          self.left_pad = line[:line.index(real_item)]

    raise RuntimeError(f'{listname} not found')


def _allowlist(source: ModuleName, clones: list[ModuleName]):
  """Add clones of `module` to bazel enabled allow lists"""
  with open(src(_ALLOWLISTS), "r+") as file:
    go_list_locator = GoListLocator(file.readlines())

    go_list_locator.locate('ProdMixedBuildsEnabledList')
    if source not in go_list_locator:
      go_list_locator.prepend([source])
    go_list_locator.prepend(clones)

    go_list_locator.locate('Bp2buildModuleAlwaysConvertList')
    if source in go_list_locator:
      go_list_locator.prepend(clones)

    file.seek(0)
    file.writelines(go_list_locator.lines)


Filter = Callable[[ModuleType, ModuleName], bool]


def module_defs(src_lines: TextIO) -> Generator[
  tuple[ModuleType, str], None, None
]:
  """
  Split `scr_lines` (an Android.bp file) into module definitions and discard
  everything else (e.g. top level comments and assignments)
  Assumes that the Android.bp file is properly formatted, specifically,
  for any module definition:
   1. the first line matches `start_pattern`, e.g. `cc_library {`
   2. the last line matches a closing curly brace, i.e. '}'
  """
  start_pattern = re.compile(r'^(?P<module_type>\w+)\s*\{\s*$')
  module_type: Optional[ModuleType] = None
  buffer = ''

  def in_module_def() -> bool:
    return buffer != ''

  for line in src_lines:
    # NB: line includes ending newline
    line = line.replace('$', '$$')  # escape Templating meta-char '$'
    if not in_module_def():
      m = start_pattern.match(line)
      if m:
        module_type = ModuleType(m.group('module_type'))
        buffer = line
    else:
      buffer += line
      if line.rstrip() == '}':
        assert in_module_def()
        # end of module definition
        yield module_type, buffer
        module_type = None
        buffer = ''


def _modify_genrule_template(buffer: str) -> str:
  # assume `out` only occurs as top-level property of a module
  # assume `out` is always a singleton array
  p = re.compile(r'[\n\r]\s+out:\s*\[[\n\r]*\s*"[^"]+(?=")', re.MULTILINE)
  g = p.search(buffer)
  index = g.end()
  return f'{buffer[: index]}-${{suffix}}{buffer[index:]}'


def cloner(src_lines: TextIO, f: Filter) -> dict[ModuleName, Template]:
  """
  For `src_lines` from an Android.bp file, find modules that satisfy the
  Filter `f` and for each such mach return a "template" text that facilitates
  changing the module's name.
  """
  # assume `name` only occurs as top-level property of a module
  name_pattern = re.compile(r'[\n\r]\s+name:\s*"(?P<name>[^"]+)(?=")',
                            re.MULTILINE)
  result = dict[ModuleName, Template]()
  for module_type, buffer in module_defs(src_lines):
    m = name_pattern.search(buffer)
    if m:
      module_name = ModuleName(m.group('name'))
      if f(module_type, module_name):
        i = m.end()
        buffer = f'{buffer[: i]}-${{suffix}}{buffer[i:]}'
        if module_type == ModuleType('genrule'):
          buffer = _modify_genrule_template(buffer)
        if module_name in result:
          logging.error(f'{module_name} already exists thus '
                        f'ignoring {module_type}')
        else:
          result[module_name] = Template(buffer)
  return result


def negate(fltr: Filter) -> Filter:
  def f(t: ModuleType, n: ModuleName) -> bool:
    return not fltr(t, n)

  return f


def conjunction(f1: Filter, f2: Filter) -> Filter:
  def f(t: ModuleType, n: ModuleName) -> bool:
    return f1(t, n) and f2(t, n)

  return f


def type_in(*module_types: str) -> Filter:
  def f(t: ModuleType, _: ModuleName) -> bool:
    return t in module_types

  return f


def name_in(*module_names: str) -> Filter:
  def f(_: ModuleType, n: ModuleName) -> bool:
    return n in module_names

  return f


def clone_and_bazel_enable(
    bp: Path,
    fltr: Filter,
    randomizer: str,
    count: int
) -> int:
  """
  In the given `bp` file select modules according to `fltr` then make `count`
  clones of each module.
  :param bp: the Android.bp file
  :param fltr: the selection criteria for modules
  :param randomizer: a common suffix substring, for randomization of names
  :param count: the number of clones to make
  :return: the number of source modules selected
  """
  with open(bp, 'r+') as f:
    ts = cloner(f, fltr)
    if len(ts) == 0:
      logging.warning(f'No matches in {bp}')
      return 0
    f.seek(0, 2)  # go to end of file
    for name, t in ts.items():
      clones = []
      for n in range(1, count + 1):
        suffix = f'{randomizer}-{n:05d}'
        f.write(t.substitute(suffix=suffix))
        clones.append(ModuleName(f'{name}-{suffix}'))
      _allowlist(name, clones)
    return len(ts)


def ensure_bpkeys_only(bps: dict[Path, Filter]) -> dict[Path, Filter]:
  expanded = dict[Path, Filter]()
  for k, fltr in bps.items():
    if k.name == 'Android.bp':
      expanded[k] = fltr
      continue
    for root, _, _ in os.walk(k, topdown=True, followlinks=False):
      f = Path(root).joinpath('Android.bp')
      if f.exists():
        expanded[f] = fltr
  return expanded


def get_cuj_group(
    bps: dict[Path, Filter],
    group_name: str
) -> CujGroup:
  bps = ensure_bpkeys_only(bps)
  bak = util.get_out_dir().joinpath('clone-cuj-backup')
  original_bp_sizes: dict[Path, int]

  def bz_counterpart(bp: Path) -> Path:
    return util.get_out_dir().joinpath('soong').joinpath('bp2build') \
      .joinpath(bp.relative_to(util.get_top_dir())).with_name('BUILD.bazel')

  def take_snapshot():
    nonlocal original_bp_sizes
    if bak.exists():
      raise RuntimeError(f'{bak} already exists, did you kill a previous '
                         f'cuj run? Delete {bak} and revert changes to '
                         f'allowlists.go and Android.bp files')
      # if first cuj_step then back up files to restore later
    for bp in bps.keys():
      bpbak = bak.joinpath(bp.relative_to(util.get_top_dir()))
      os.makedirs(os.path.dirname(bpbak))
      shutil.copy(bp, bpbak)
    original_bp_sizes = {bp: os.stat(bp).st_size for bp in bps.keys()}
    shutil.copy(src(_ALLOWLISTS), bak.joinpath('allowlists.go'))

  def restore_snapshot():
    shutil.copy(bak.joinpath('allowlists.go'), src(_ALLOWLISTS))
    # touch to update mtime; ctime is ignored by ninja
    src(_ALLOWLISTS).touch(exist_ok=True)
    for bp in bps.keys():
      bpbak = bak.joinpath(bp.relative_to(util.get_top_dir()))
      shutil.copy(bpbak, bp)
      # touch to update mtime; ctime is ignored by ninja
      bp.touch(exist_ok=True)

  def apply_change(n: int):
    r = f'{str(uuid.uuid4()):.6}'  # cache-busting
    ms = {bp: clone_and_bazel_enable(bp, f, r, n) for bp, f in bps.items()}
    ms = {bp: m for bp, m in ms.items() if m > 0}
    tot_m = sum(m for _, m in ms.items())
    output = [
      'Cloning changes',
      f'{n:4,} X {tot_m:3,} = {n * tot_m} in {len(ms)} Android.bp\n'
    ]
    output.extend([
      f'{n:4,} X {m:3,} = {n * m:5,} in {bp.relative_to(util.get_top_dir())}'
      for bp, m in ms.items()])
    logging.info('\n'.join(output))

  def display_sizes():
    output = ['Affected Android.bp size changes']
    for bp, f in bps.items():
      new_bp = os.stat(bp).st_size
      old_bp = original_bp_sizes[bp]
      bp_delta = new_bp - old_bp
      bz = bz_counterpart(bp)
      output += [
        f'{old_bp:10,} + {bp_delta:8,} => {new_bp:10,} bytes '
        f'{bp.relative_to(util.get_top_dir())}',
        f'{os.stat(bz).st_size:10,} bytes '
        f'$OUTDIR/{bz.relative_to(util.get_out_dir())}']
    logging.info('\n'.join(output))

  if 'CLONE' in os.environ:
    counts = [int(s) for s in os.environ['CLONE'].split(',')]
  else:
    counts = [1, 500, 1000, 1500, 2000]
    logging.info(f'Will clone {",".join(str(i) for i in counts)} in cujs. '
                 f'You may specify alternative counts with CLONE env var, '
                 f'e.g. CLONE = 1,10,100,1000')
  first_bp = next(iter(bps.keys()))

  def modify_bp():
    with open(first_bp, mode='a') as f:
      f.write(f'//post clone modification {uuid.uuid4()}\n')

  steps: list[CujStep] = []
  for i, count in enumerate(counts):
    steps.append(CujStep(
      verb=str(count),
      apply_change=cuj.sequence(take_snapshot if i == 0 else restore_snapshot,
                                functools.partial(apply_change, count)),
      verify=display_sizes))
    steps.append(CujStep(
      verb=f'bp after {count}',
      apply_change=modify_bp
    ))
    if i == len(counts) - 1:
      steps.append(CujStep(
        verb='revert',
        apply_change=cuj.sequence(restore_snapshot, lambda: shutil.rmtree(bak)),
        verify=display_sizes))

  return CujGroup(group_name, steps)


def main():
  """
  provided only for manual run;
  use incremental_build.sh to invoke the cuj instead
  """
  p = argparse.ArgumentParser()
  p.add_argument('--module', '-m', default='adbd',
                 help='name of the module to clone; default=%(default)s')
  p.add_argument('--count', '-n', default=100, type=int,
                 help='number of times to clone; default: %(default)s')
  adb_bp = util.get_top_dir().joinpath('packages/modules/adb/Android.bp')
  p.add_argument('androidbp', nargs='?', default=adb_bp, type=Path,
                 help='absolute path to Android.bp file; default=%(default)s')
  options = p.parse_args()
  clone_and_bazel_enable(bp=options.androidbp,
                         fltr=name_in(options.module),
                         randomizer=f'random{random.randint(1, 99):02d}',
                         count=options.count)
  logging.warning('Changes made to your source tree; TIP: `repo status`')


if __name__ == '__main__':
  logging.root.setLevel(logging.INFO)
  main()
