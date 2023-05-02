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
import argparse
import dataclasses
import logging
import os
import re
import shutil
import subprocess
from pathlib import Path

import util


@dataclasses.dataclass(frozen=True)
class Location:
  file: Path
  start: int
  end: int


def bpmodify(*args) -> subprocess.CompletedProcess:
  s = '/usr/local/google/home/usta/aosp-master-with-phones/out/host/linux-x86/bin/bpmodify'
  return subprocess.run(
      [s, *args, util.get_top_dir().joinpath('packages')],
      check=False,
      capture_output=True,
      text=True)


def _locate(modules: list[str]) -> dict[str, Location]:
  p = bpmodify('-m', ",".join(modules))
  locations = {}
  escaped = [re.escape(m) for m in modules]
  pattern = f'module (?P<module>{"|".join(escaped)}) at (?P<file>.*):(?P<start>\\d+)-(?P<end>\\d+)'
  for line in p.stderr.split('\n'):
    match = re.fullmatch(pattern, line)
    if match:
      locations[match.group("module")] = Location(Path(match.group("file")),
                                                  int(match.group("start")),
                                                  int(match.group("end")))
  return locations


def clone(module: str, location: Location, count: int) -> Path:
  """returns the back-up'ed Android.bp.bak file that contained the module"""
  with open(location.file, 'r') as f:
    in_lines = f.readlines()
  name_pattern = f'name:\\s*"{module}"'
  # Copy the lines.
  out_lines = in_lines[0: location.end]
  for i in range(0, count):
    for j in range(location.start - 1, location.end):
      line = in_lines[j]
      line = re.sub(name_pattern, f'name: "{module}-{i + 1}"', line)
      print(line[0:-1])
      out_lines.append(line)
    out_lines.append("")
  out_lines.extend(in_lines[location.end:])
  # Write the lines back to the file.
  bak = location.file.with_name(f'{location.file.name}.bak')
  shutil.copy(location.file, bak)
  with open(location.file, 'w') as f:
    f.writelines(out_lines)
  return bak


def main_method(modules: list[str], count: int = 1) -> list[Path]:
  module_locations = _locate(modules)
  paths = []
  for (m, l) in module_locations.items():
    bak = clone(m, l, count)
    paths.append(bak)
    print(f'clone {m} {l}')
  return paths


def main():
  logging.root.setLevel(logging.INFO)
  if not os.environ.get('TARGET_PRODUCT'):
    logging.error(
        f'run:\n'
        f'  source {util.get_top_dir().joinpath("build/envsetup.sh")}\n'
        f'  lunch\n'
        f'  m blueprint_tools')
    exit(1)

  p = argparse.ArgumentParser(formatter_class=argparse.RawTextHelpFormatter)
  p.add_argument('-n', '--count', type=int, default=1)
  p.add_argument('modules', nargs='+')
  options = p.parse_args()
  modules: list[str] = options.modules
  count: int = options.count
  main_method(modules, count)

  # p = bpmodify('-m=adbd', '--property=name', '--replace-property=adbd=adbd-2')
  # print(p.stdout)


if __name__ == '__main__':
  logging.root.setLevel(logging.INFO)
  main()
