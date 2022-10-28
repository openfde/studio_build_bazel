# Copyright (C) 2022 The Android Open Source Project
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
import csv
import functools
import logging
import os
import re
import subprocess
from pathlib import Path
from typing import Final
from typing import Generator

from future.moves import sys

DEFAULT_TIMING_LOGS_DIR: Final[str] = 'timing_logs'
INDICATOR_FILE: Final[str] = 'build/soong/soong_ui.bash'
SUMMARY_CSV: Final[str] = 'summary.csv'

IMPORTANT_METRICS: list[str] = ['soong/bootstrap', 'soong_build/_.bazel',
                                'ninja/ninja', 'bp2build/',
                                'symlink_forest/']


def get_summary_cmd(d: Path) -> str:
  """
  :param d: the path to log directory
  :return: a quick shell command to view some collected metrics
  """
  summary_csv = d.joinpath(SUMMARY_CSV)
  headers: list[str] = []
  if summary_csv.exists():
    with open(summary_csv) as r:
      reader = csv.DictReader(r)
      headers = reader.fieldnames or []

  columns: list[int] = []
  for h in IMPORTANT_METRICS:
    try:
      i = headers.index(h)
      columns.append(i)
    except ValueError:
      continue
  columns.sort()
  f = ','.join(str(i + 1) for i in columns)
  return f'cut -d, -f1-7,{f} "{summary_csv.absolute()}" | column -t -s,'


@functools.cache
def get_top_dir(d: Path = Path('.').absolute()) -> Path:
  """Get the path to the root of the Android source tree"""
  logging.debug('Checking if Android source tree root is %s', d)
  if d.parent == d:
    sys.exit('Unable to find ROOT source directory, specifically,'
             f'{INDICATOR_FILE} not found anywhere. '
             'Try `m nothing` and `repo sync`')
  if d.joinpath(INDICATOR_FILE).is_file():
    logging.info('Android source tree root = %s', d)
    return d
  return get_top_dir(d.parent)


@functools.cache
def get_out_dir() -> Path:
  out_dir = os.environ.get('OUT_DIR')
  return Path(out_dir) if out_dir else get_top_dir().joinpath('out')


def is_interactive_shell() -> bool:
  return sys.__stdin__.isatty() and sys.__stdout__.isatty() \
         and sys.__stderr__.isatty()


def _next_file_helper(filename: str) -> str:
  name = re.sub(r'(?<=-)\d+(?=(\..*)?$)', lambda d: str(int(d.group(0)) + 1),
                filename)
  if name == filename:
    name = re.sub(r'(\..*)$', r'-1\1', name, 1)
  if name == filename:
    name = f'{name}-1'
  return name


def next_file(path: Path) -> Generator[Path, None, None]:
  """
  :return a new Path with an increasing number suffix to the name
  e.g. _to_file('a.txt') = a-5.txt (if a-4.txt already exists)
  """
  path.parent.mkdir(parents=True, exist_ok=True)
  while True:
    name = _next_file_helper(path.name)
    path = path.parent.joinpath(name)
    if not path.exists():
      yield path


# run with pytest
def test_next_file_helper():
  assert _next_file_helper('output') == 'output-1'
  assert _next_file_helper('output.txt') == 'output-1.txt'
  assert _next_file_helper('output-1.txt') == 'output-2.txt'
  assert _next_file_helper('output-9.txt') == 'output-10.txt'
  assert _next_file_helper('output-10.txt') == 'output-11.txt'


def has_uncommitted_changed() -> bool:
  """
  effectively a quick 'repo status' that fails fast
  if any project has uncommitted changes
  """
  for cmd in ['diff', 'diff --staged']:
    diff = subprocess.run(
        args=f'repo forall -c git {cmd} --quiet --exit-code'.split(),
        cwd=get_top_dir(), text=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL)
    if diff.returncode != 0:
      return True
  return False


@functools.cache
def is_ninja_dry_run(ninja_args: str = None) -> bool:
  if ninja_args is None:
    ninja_args = os.environ.get('NINJA_ARGS') or ''
  ninja_dry_run = re.compile(r'(?:^|\s)-n\b')
  return ninja_dry_run.search(ninja_args) is not None


def count_explanations(process_log_file: Path) -> int:
  """
  Builds are run with '-d explain' flag and ninja's explanations for running an
  action (except for phony outputs) are counted. The text of the explanations
  helps debugging. The count is an over-approximation of actions run, but it
  will be ZERO for a no-op build.
  """
  explanations = 0
  pattern = re.compile(
      r'^ninja explain:(?! edge with output .* is a phony output,'
      r' so is always dirty$)')
  with open(process_log_file) as f:
    for line in f:
      if pattern.match(line):
        explanations += 1
  return explanations


def is_git_repo(p: Path) -> bool:
  """checks if p is in a directory that's under git version control"""
  git = subprocess.run(args=f'git remote'.split(), cwd=p,
                       stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL)
  return git.returncode == 0
