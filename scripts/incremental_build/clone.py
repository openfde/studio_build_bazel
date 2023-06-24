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
from pathlib import Path
from string import Template
from typing import Final
from typing import Optional
from typing import TextIO

import util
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


def locate(src_lines: TextIO, module: str) -> tuple[str, str] | None:
  """
  For `src_lines` from an Android.bp file, find the `module` and return the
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
  module_type = ''
  buffer = ''

  def in_module_def() -> bool:
    return buffer != ''

  for line in src_lines:
    # escape `$`, the templating metacharacter
    line = line.replace('$', '$$')
    if not in_module_def():
      m = start_pattern.match(line)
      if m:
        buffer = line.replace('$', '$$')
        module_type = m.group('module_type')
      continue

    if line.rstrip() == '}':
      assert in_module_def()
      # end of module definition
      if found:
        buffer += line
        return module_type, buffer
      else:
        # discard
        buffer = ''
        continue

    if not found:
      m = name_pattern.search(line)
      found = m and m.group('module') == module
      if found:
        line = f'{line[: m.end("module")]}-$n{line[m.end("module"):]}'

    buffer += line
  return None


def cloner(src_lines: TextIO, module: str) -> Optional[Template]:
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

  result = locate(src_lines, module)
  if result is None:
    return None

  module_type, t = result
  if module_type == 'genrule':
    m = out_pattern.search(t)
    t = f'{t[: m.end()]}-$n{t[m.end():]}'

  return Template(t)


def clone_and_bazel_enable(bp: Path, modules: tuple[str, ...], count: int):
  with open(bp, 'r+') as f:
    ts = []
    for module in modules:
      f.seek(0)
      t = cloner(f, module)
      if t is None:
        logging.error(f'Couldn\'t find {module} in {bp}')
      else:
        ts.append(t)
    f.seek(0, 2)  # go to end of file
    for t in ts:
      for i in range(count):
        f.write(t.substitute(n=i + 1))

  _allowlist(module, count)


def get_cuj_group(
    bp_mods: dict[Path, tuple[str, ...]],
    group_name: str = None
) -> CujGroup:
  bak = util.get_out_dir().joinpath('bak')
  backedup = False

  def helper(count: int):
    nonlocal backedup
    if not backedup:
      if bak.exists():
        raise RuntimeError(f'{bak} already exists, did you kill a previous '
                           f'cuj run? Delete {bak} and revert changes to '
                           f'allowlists.go and Android.bp files')
      backedup = True
      # if first cuj_step then back up files to restore later
      for bp in bp_mods.keys():
        bpbak = bak.joinpath(bp.relative_to(util.get_top_dir()))
        os.makedirs(os.path.dirname(bpbak))
        shutil.copy(bp, bpbak)
      shutil.copy(src(_ALLOWLISTS), bak.joinpath('allowlists.go'))
    else:
      shutil.copy(bak.joinpath('allowlists.go'), src(_ALLOWLISTS))
      for bp in bp_mods.keys():
        shutil.copy(bak.joinpath(bp.relative_to(util.get_top_dir())), bp)
    for bp, modules in bp_mods.items():
      clone_and_bazel_enable(bp, modules, count)

  def revert():
    shutil.move(bak.joinpath('allowlists.go'), src(_ALLOWLISTS))
    # touch to update mtime; ctime is ignored by ninja
    src(_ALLOWLISTS).touch(exist_ok=True)
    for bp in bp_mods.keys():
      shutil.move(bak.joinpath(bp.relative_to(util.get_top_dir())), bp)
      # touch to update mtime; ctime is ignored by ninja
      bp.touch(exist_ok=True)
    shutil.rmtree(bak)

  counts: Final[list[int]] = [1, 500, 1000, 5000, 10_000, 15_000]
  steps = [CujStep(verb=str(count),
                   apply_change=functools.partial(helper, count))
           for count in counts]
  steps.append(CujStep(verb='0', apply_change=revert))
  if group_name is None:
    mods = ' '.join(' '.join(m) for m in bp_mods.values())
    group_name = f'clone {mods}'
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
  clone_and_bazel_enable(options.androidbp, options.module, options.count)
  logging.warning('Changes made to your source tree; TIP: `repo status`')


if __name__ == '__main__':
  logging.root.setLevel(logging.INFO)
  main()
