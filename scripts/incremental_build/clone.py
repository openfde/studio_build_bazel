#!/usr/bin/env python3
#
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

#
# Gather and print top-line performance metrics for the android build
#
import functools
import re
import shutil
import subprocess
import uuid
from pathlib import Path
from typing import Final

import util
from cuj import CujGroup
from cuj import CujStep
from cuj import src

_ALLOWLISTS = 'build/soong/android/allowlists/allowlists.go'


def _bpmodify(*args) -> subprocess.CompletedProcess:
  binary = util.get_out_dir().joinpath('host/linux-x86/bin/bpmodify')
  if not binary.exists():
    subprocess.run([
        'build/soong/soong_ui.bash', '--make-mode', '--skip-soong-tests',
        'bpmodify'
    ], cwd=util.get_top_dir(), check=True, shell=False)
  return subprocess.run(
      [binary, *args, util.get_top_dir().joinpath('packages')],
      check=False,
      capture_output=True,
      cwd=util.get_top_dir(),
      shell=False,
      text=True)


def _allowlist(module: str, count: int):
  start = re.compile(r'^\s*ProdMixedBuildsEnabledList\s*=\s*\[]string\{\s*$')
  newlines = []
  with open(src(_ALLOWLISTS), "r+") as file:
    for line in file.readlines():
      newlines.append(line)
      if start.match(line):
        newlines.append(f'"{module}",\n')
        newlines.extend([f'"{module}-{i + 1}",\n' for i in range(0, count)])
    file.seek(0)
    file.writelines(newlines)


def _clone(androidbp: Path, module: str, count: int):
  name_pattern = re.compile(
      r'^(?P<prefix>\s*name:\s*")(?P<name>\w+)(?P<suffix>",?.*)$')
  # we'll assume that the Android.bp file is properly formatted,
  # specifically, a module definition's
  # first line matches `start_pattern` and
  # its last line matches `end_pattern`
  start_pattern = re.compile(r'^\w+\s*\{\s*$')  # e.g. `cc_library {`
  end_pattern = re.compile(r'^}\s*$')  # `i.e. `?`
  found = False
  with open(androidbp, 'r+') as f:
    current_module: list[str] = []
    for line in f:
      if not found:
        m = name_pattern.match(line)
        if m:
          found = m.group('name') == module
          if not found:
            current_module.clear()
      if len(current_module) or start_pattern.match(line):
        current_module.append(line)
        if end_pattern.match(line):
          if found:
            break
          else:
            current_module.clear()
    if len(current_module) == 0:
      raise RuntimeError(f'Couldn\'t find {module} in {androidbp}')
    f.seek(0, 2)
    for i in range(0, count):
      for line in current_module:
        line = re.sub(name_pattern,
                      f'\\g<prefix>\\g<name>-{i + 1}\\g<suffix>', line)
        f.write(line)


def get_cuj_group(androidbp: Path, module: str) -> CujGroup:
  backup_android: Path
  backup_allowlist: Path

  points: Final[list[int]] = [
      1, 100, 500, 1000, 2000, 4000, 6000, 8000, 10000, 0]

  def f(n: int):
    nonlocal backup_allowlist, backup_android, points
    if n == points[0]:
      marker = uuid.uuid4()
      backup_android = shutil.copy(
          androidbp,
          util.get_out_dir().joinpath(f'android.bp.{marker}'))
      backup_allowlist = shutil.copy(
          src(_ALLOWLISTS),
          util.get_out_dir().joinpath(f'allowlists.go.{marker}'))
    elif n == 0:
      assert n == 0
      shutil.move(backup_android, androidbp)
      shutil.move(backup_allowlist, src(_ALLOWLISTS))
    else:
      shutil.copy(backup_android, androidbp)
      shutil.copy(backup_allowlist, src(_ALLOWLISTS))

    if n != 0:
      _clone(androidbp, module, n)
      _allowlist(module, n)

  return CujGroup(f'clone-{module}', [CujStep(
      verb=str(n),
      apply_change=functools.partial(f, n),
  ) for n in points])
