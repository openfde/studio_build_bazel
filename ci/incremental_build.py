#!/usr/bin/env python3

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

"""
A tool for running builds (soong or b) and measuring the time taken./--repeat()
"""

import argparse
import dataclasses
import datetime
import functools
import logging
import os
import re
import shutil
import subprocess
import sys
import textwrap
import time
from pathlib import Path
from typing import Callable
from typing import Final
from typing import Mapping
from typing import TypeVar

INDICATOR_FILE: Final[str] = 'build/soong/soong_ui.bash'
"""This file path is relative to the source tree root"""

repeat_count: int
"""Repeating a build should be a no-op but that has not been the case.
This instructs a build to be repeated such that we can detect anomalies"""


@functools.cache
def get_top(d: Path = Path('.').absolute()) -> Path:
  """Get the path to the root of the Android source tree"""
  logging.debug('Checking if Android source tree root is %s', d)
  if d.parent == d:
    raise RuntimeError('Unable to find ROOT source directory')
  if d.joinpath(INDICATOR_FILE).is_file():
    logging.info('Android source tree root = %s', d)
    return d
  return get_top(d.parent)


T = TypeVar('T')


def timed(fn: Callable[[...], T]):
  """A decorator to time a function"""

  @functools.wraps(fn)
  def wrapped(*args, **kwargs) -> T:
    start = time.perf_counter()
    result = fn(*args, **kwargs)
    finish = time.perf_counter()
    elapsed = datetime.timedelta(seconds=finish - start)
    logging.info('Elapsed time(%s): %s', fn.__name__, elapsed)
    return result

  return wrapped


def repeat(fn: Callable[[...], None]):
  """a decorator to repeat a function"""

  @functools.wraps(fn)
  def wrapped(*args, **kwargs):
    def ordinal_suffix(i: int) -> str:
      unit = i % 10
      if unit == 1:
        return 'st'
      if unit == 2:
        return 'nd'
      if unit == 3:
        return 'rd'
      return 'th'

    for i in range(0, 1 + repeat_count):
      if i > 0:
        logging.info('Repeating %s for %d-%s time', fn.__name__, i,
                     ordinal_suffix(i))
      fn(*args, **kwargs)

  return wrapped


@dataclasses.dataclass(frozen=True)
class Cuj:
  name: str
  do_hook: Callable[[], None]
  undo_hook: Callable[[], None]


def summarize(process_log_file: Path):
  explanations = 0
  pattern = re.compile(
      r'^ninja explain:(?!> edge with output .* is a phony output,'
      r' so is always dirty)$')
  with open(process_log_file) as f:
    for line in f:
      if pattern.match(line):
        explanations += 1
  if explanations == 0:
    logging.info('Build was a NULL build')
  else:
    logging.info('Build had %d explanation lines', explanations)


@repeat
@timed
def build(
    targets: list[str],
    is_bazel: bool,
    process_log_file: Path,
    allow_dry_run: bool = False
):
  ninja_args = os.environ.get('NINJA_ARGS') or ''
  if ninja_args != '':
    ninja_args += ' '
  ninja_args += '-d explain --quiet'
  pattern = re.compile(r'(?:^|\s)-n\b')
  if not allow_dry_run and pattern.search(ninja_args):
    logging.warning('ignoring "-n" ')
    ninja_args = pattern.sub('', ninja_args)
  cmd = ('source build/envsetup.sh && b build' if is_bazel else
         'build/soong/soong_ui.bash --make-mode --skip-soong-tests')
  cmd += ' '
  cmd += ' '.join(targets)
  overrides: Mapping[str, str] = {'NINJA_ARGS': ninja_args,
                                  'TARGET_BUILD_VARIANT': 'userdebug',
                                  'TARGET_PRODUCT': 'aosp_arm64'
                                  }
  env: Mapping[str, str] = {**os.environ, **overrides}
  logging.info(cmd)
  if logging.root.level <= logging.DEBUG:
    env_for_logging = [f'{k}={v}' for (k, v) in env.items()]
    env_for_logging.sort()
    env_string = '\n  '.join(env_for_logging)
    logging.debug('Env vars are:\n  %s', env_string)
  else:
    env_for_logging = [f'{k}={v}' for (k, v) in overrides.items()]
    env_string = '\n  '.join(env_for_logging)
    logging.info('Added env vars are:\n  %s', env_string)

  with open(process_log_file, 'a') as f:
    logging.info('see %s', process_log_file)
    f.write('''
 _____   _                    _     ___          _   _      _
|_   _| (_)  _ __    ___   __| |   | _ )  _  _  (_) | |  __| |
  | |   | | | '  \  / -_) / _` |   | _ \ | || | | | | | / _` |
  |_|   |_| |_|_|_| \___| \__,_|   |___/  \_,_| |_| |_| \__,_|
''')
    f.write(datetime.datetime.now().strftime('%m/%d/%Y %H:%M:%s\n'))
    p = subprocess.run(cmd,
                       check=False,
                       cwd=get_top(),
                       env=env,
                       text=True,
                       shell=True,
                       stdout=f,
                       stderr=f)
  # TODO(usta): `shell=False` when build/envsetup.sh needn't be sourced for `b`

  if p.returncode != 0:
    raise SystemExit(
        f'subprocess yielded {p.returncode} see {process_log_file}')
  summarize(process_log_file)


def touch(p: Path, parents: bool = False):
  def mtime():
    logging.debug('mtime of %s: %s',
                  p.relative_to(get_top()),
                  datetime.datetime.fromtimestamp(p.stat().st_mtime))

  if not p.parent.exists():
    if parents:
      p.parent.mkdir(parents=True, exist_ok=True)
    else:
      raise SystemExit(f'Directory does not exist: {p.parent}')
  if p.exists():
    mtime()
  p.touch()
  mtime()


def create_c_file(f: Path, parents: bool = False):
  touch(f, parents)
  with open(f, 'w') as f:
    f.write('''
#include <stdio.h>
int main(){
  printf("Hello World");
  return 0;
}
''')


def validate_int_in_range(lo: int, hi: int) -> Callable[[str], int]:
  def validate(i: str) -> int:
    if lo <= int(i) <= hi:
      return int(i)
    raise argparse.ArgumentError(argument=None,
                                 message=f'Invalid argument: {i},'
                                         f'expected {min} <= {i} <= {max}')

  return validate


class ValidateTargets(argparse.Action):
  """Ensures targets are either all soong or all bazel and not intermingled.
  In case of bazel targets, also sets `is_bazel` to `True`"""

  def __call__(self, parser, namespace, values, option_string=None):
    bazel_labels = [target for target
                    in values if re.match(r'^//', target)]
    if 0 < len(bazel_labels) < len(values):
      raise argparse.ArgumentError(
          argument=None,
          message=f'Dont mix bazel labels with soong targets: {bazel_labels}')
    setattr(namespace, self.dest, values)
    setattr(namespace, 'is_bazel', len(bazel_labels) > 0)


def main():
  """
  Runs the provided targets under various CUJs while timing them. In pseudocode:

    time m droid dist
    for each cuj:
        make relevant changes
        time m droid dist
        revert those changes
        time m droid dist
  """

  def noop():
    logging.debug('do nothing')

  unreferenced = get_top().joinpath(
      'bionic/libc/arch-common/bionic/unreferenced-test-file.c')
  cujs: Final[list[Cuj]] = [Cuj('noop', noop, noop), Cuj(
      'touch root Android.bp',
      do_hook=lambda: touch(get_top().joinpath('Android.bp')),
      undo_hook=noop
  ), Cuj(
      'new empty Android.bp',
      do_hook=lambda: touch(get_top().joinpath('some_directory/Android.bp'),
                            parents=True),
      undo_hook=lambda: shutil.rmtree(get_top().joinpath('some_directory'))
  ), Cuj(
      'new unreferenced c file',
      do_hook=lambda: create_c_file(unreferenced),
      undo_hook=unreferenced.unlink
  )]

  p = argparse.ArgumentParser(
      formatter_class=argparse.RawTextHelpFormatter,
      description='' +
                  textwrap.dedent(sys.modules[__name__].__doc__) +
                  textwrap.dedent(main.__doc__))

  cuj_list = '\n'.join([f'{i}: {cuj.name}' for i, cuj in enumerate(cujs)])
  p.add_argument('-c', '--cujs', nargs='*',
                 type=validate_int_in_range(0, len(cujs) - 1),
                 required=True,
                 help=f'The index number for the CUJ(s):\n{cuj_list}')

  p.add_argument('-r', '--repeat', type=validate_int_in_range(0, 10), default=1,
                 help='The number of times to repeat the build invocation. '
                      'If 0, then will not repeat (i.e. do exactly once). '
                      'Defaults to %(default)d')

  log_levels = dict(getattr(logging, '_levelToName')).values()
  p.add_argument('-v', '--verbosity', choices=log_levels, default='INFO',
                 help='Log level, defaults to %(default)s')

  p.add_argument('targets', nargs='*',
                 action=ValidateTargets,
                 help='Targets to run, defaults to %(default)s',
                 default=['droid', 'dist'])

  options = p.parse_args()
  if options.verbosity:
    logging.root.setLevel(options.verbosity)
  global repeat_count
  repeat_count = options.repeat

  def get_file(cuj_name: str) -> Path:
    out_dir = os.environ.get('OUT_DIR')
    f = (Path(out_dir) if out_dir else get_top().joinpath('out')).joinpath(
        'timing_logs').joinpath(f'{cuj_name.replace(" ", "_")}.log')
    f.parent.mkdir(parents=True, exist_ok=True)
    f.touch()
    return f

  logging.info('START initial build')
  build(options.targets, options.is_bazel, get_file('initial build'))
  logging.info('DONE initial build\n\n')

  for i, cuj in enumerate(cujs):
    if options.cujs and i not in options.cujs:
      logging.debug('Ignoring cuj "%s"', cuj.name)
      continue
    logging.info('START "%s"', cuj.name)
    cuj.do_hook()
    build(options.targets, options.is_bazel,
          get_file(cuj.name), allow_dry_run=True)
    logging.info('Revert change from "%s"', cuj.name)
    cuj.undo_hook()
    build(options.targets, options.is_bazel,
          get_file(cuj.name + ' undo'), allow_dry_run=False)
    logging.info('DONE "%s"\n\n', cuj.name)


if __name__ == '__main__':
  main()
