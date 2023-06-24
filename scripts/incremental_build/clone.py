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
import re
import shutil
import uuid
from pathlib import Path
from string import Template
from typing import Callable
from typing import NewType
from typing import Optional
from typing import TextIO

import util
import cuj
from cuj import CujGroup
from cuj import CujStep
from cuj import src

_ALLOWLISTS = 'build/soong/android/allowlists/allowlists.go'


@dataclasses.dataclass
class GoList:
  """
  For the lines representing some GO source file, the window `[begin, end)`
  would be the source code that defines a Go `[]string`
  """
  lines: list[str]
  begin: int = -1
  end: int = -1

  def has_module(self, module: str) -> bool:
    for i in range(self.begin, self.end):
      if f'"{module}"' in self.lines[i]:
        return True
    return False

  def insert_clones(self, module: str, count: int):
    clones = [f'\t\t"{module}-{i + 1}",\n' for i in range(0, count)]
    self.lines = self.lines[0:self.begin] + clones + self.lines[self.begin:]
    self.end += count

  def locate(self, listname: str):
    start = re.compile(r'^\s*{l}\s=\s*\[]string\{{\s*$'.format(l=listname))
    self.begin = -1
    for i, line in enumerate(self.lines):
      if self.begin == -1 and start.match(line):
        self.begin = i + 1
      elif self.begin != -1 and line.strip() == '}':
        self.end = i
        return
    raise RuntimeError(f'{listname} not found')


def _allowlist(module: str, count: int):
  """Add clones of `module` to bazel enabled allow lists"""
  with open(src(_ALLOWLISTS), "r+") as file:
    golist = GoList(file.readlines())
    golist.locate('ProdMixedBuildsEnabledList')
    golist.insert_clones(module, count)
    golist.locate('Bp2buildModuleAlwaysConvertList')
    if golist.has_module(module):
      golist.insert_clones(module, count)

    file.seek(0)
    file.writelines(golist.lines)


ModuleType = NewType('ModuleType', str)
ModuleName = NewType('ModuleName', str)

Filter = Callable[[ModuleType, ModuleName], bool]


def locate(src_lines: TextIO, f: Filter) -> dict[
  ModuleType, list[tuple[ModuleName, str]]]:
  """
  For `src_lines` from an Android.bp file, find the `module` and return
  a "template" text that allows the name to be modified.
  """
  # assume that the Android.bp file is properly formatted,
  # specifically, for any module definition:
  # 1. its first line matches `start_pattern` and
  # 2. its last line matches a closing curly brace, i.e. '}'
  # e.g. `cc_library {`
  start_pattern = re.compile(r'^(?P<module_type>\w+)\s*\{\s*$')
  # assume `name` only occurs as top-level property of a module
  name_pattern = re.compile(r'\bname:\s*"(?P<module>[^"]+)"')

  found = False
  module_type: Optional[ModuleType] = None
  module_name: Optional[ModuleName] = None

  buffer = ''
  result = dict[ModuleType, list[tuple[ModuleName, str]]]()

  def in_module_def() -> bool:
    return buffer != ''

  for line in src_lines:
    # escape `$`, the templating metacharacter
    line = line.replace('$', '$$')
    if not in_module_def():
      m = start_pattern.match(line)
      if m:
        buffer = line.replace('$', '$$')
        module_type = ModuleType(m.group('module_type'))
      continue

    if line.rstrip() == '}':
      assert in_module_def()
      # end of module definition
      if found:
        buffer += line
        result[module_type] = result.get(module_type) or []
        result[module_type].append((module_name, buffer))
        found = False
      # reset
      buffer = ''
      module_name = None
      module_type = None
      continue
    elif not found:
      m = name_pattern.search(line)
      if m:
        module_name = ModuleName(m.group('module'))
        found = f(module_type, module_name)
        if found:
          i = m.end("module")
          line = f'{line[: i]}-${{n}}{line[i:]}'

    buffer += line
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


def cloner(src_lines: TextIO, f: Filter) -> dict[ModuleName, Template]:
  """
  In the given Android.bp file, find the `module` and make `count` copies
  which are identical except for their names that are '{module}-{i}'
  for i=1 to `count`
  Some operations here could be better handled with `bpmodify`.
  """
  # assume `out` only occurs as top-level property of a module
  # assume `out` is always a singleton array
  out_pattern = re.compile(r'[\n\r]\s+out:\s*\[[\n\r]*\s*"[^"]+(?=")',
                           re.MULTILINE)

  matches = locate(src_lines, f)
  result = {}
  for module_type, ts in matches.items():
    for name, t in ts:
      if module_type == 'genrule':
        m = out_pattern.search(t)
        t = f'{t[: m.end()]}-$n{t[m.end():]}'
      result[name] = Template(t)

  return result


def clone_and_bazel_enable(bp: Path, fltr: Filter, count: int) -> int:
  """
  In the given `bp` file select modules according to `fltr` then make `count`
  clones of each module.
  :param bp: the Android.bp file
  :param fltr: the selection criteria for modules
  :param count: the number of clones to make
  :return: the number of source modules selected
  """
  with open(bp, 'r+') as f:
    ts = cloner(f, fltr)
    if len(ts) == 0:
      logging.error(f'Couldn\'t find any matches in {bp}')
    f.seek(0, 2)  # go to end of file
    for name, t in ts.items():
      _allowlist(name, count)
      for i in range(count):
        f.write(t.substitute(n=i + 1))
    return len(ts)


def get_cuj_group(
    bps: dict[Path, Filter],
    group_name: str
) -> CujGroup:
  bak = util.get_out_dir().joinpath('clone-cuj-backup')
  original_bp_sizes: dict[Path, int]

  def bz_counterpart(bp: Path) -> Path:
    return util.get_out_dir().joinpath('soong').joinpath('bp2build') \
      .joinpath(bp.relative_to(util.get_top_dir())).with_name('BUILD.bazel')

  def snapshot():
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
    shutil.move(bak.joinpath('allowlists.go'), src(_ALLOWLISTS))
    # touch to update mtime; ctime is ignored by ninja
    src(_ALLOWLISTS).touch(exist_ok=True)
    for bp in bps.keys():
      bpbak = bak.joinpath(bp.relative_to(util.get_top_dir()))
      shutil.copy(bpbak, bp)
      # touch to update mtime; ctime is ignored by ninja
      bp.touch(exist_ok=True)
    shutil.rmtree(bak)

  def apply_change(n: int):
    output = ['Module cloning by Android.bp']
    for bp, f in bps.items():
      module_count = clone_and_bazel_enable(bp, f, n)
      output += [
        f'{module_count:3,} X {n:4,} = {module_count * n:5,} clones '
        f'{bp.relative_to(util.get_top_dir())}']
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
      apply_change=cuj.sequence(snapshot if i == 0 else restore_snapshot,
                                functools.partial(apply_change, count)),
      verify=display_sizes))
    steps.append(CujStep(
      verb=f'modify bp aft {i}',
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
  clone_and_bazel_enable(options.androidbp,
                         name_in(options.module),
                         options.count)
  logging.warning('Changes made to your source tree; TIP: `repo status`')


if __name__ == '__main__':
  logging.root.setLevel(logging.INFO)
  main()
