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
import time
from pathlib import Path
from typing import Callable
from typing import Final
from typing import Mapping

# this file's existent relative to a directory D is chosen as an indicator of D
# being the root of the Android source tree
INDICATOR_FILE: Final[str] = 'build/soong/soong_ui.bash'

logger: logging.Logger = logging.root
repeat_count: int


# Get the path to the root of the Android source tree
@functools.cache
def get_top(d: Path = Path('.').absolute()) -> Path:
  logging.debug(f'Checking if Android source tree root is {d}')
  if d.parent == d:
    raise RuntimeError('Unable to find ROOT source directory')
  if d.joinpath(INDICATOR_FILE).is_file():
    logging.info(f'Android source tree root = {d}')
    return d
  return get_top(d.parent)


def timed(fn_name: str):
  def wrapper(fn: Callable):
    @functools.wraps(fn)
    def wrapped(*args, **kwargs):
      start = time.perf_counter()
      result = fn(*args, **kwargs)
      finish = time.perf_counter()
      elapsed = datetime.timedelta(seconds=finish - start)
      logging.info(f'Elapsed time: {elapsed} for {fn_name}')
      return result

    return wrapped

  return wrapper


def repeat(fn: Callable):
  @functools.wraps(fn)
  def wrapped(*args, **kwargs):
    for i in range(0, repeat_count):
      fn(*args, **kwargs)

  return wrapped


@dataclasses.dataclass(frozen=True)
class Cuj:
  name: str
  do_hook: Callable[[], None]
  undo_hook: Callable[[], None]


@repeat  # to discover anomalies - 2nd and subsequent builds should be no-op
@timed(fn_name='BUILD')
def build(
    targets: list[str],
    is_bazel: bool,
    allow_dry_run: bool = False
):
  ninja_args: str = os.environ.get('NINJA_ARGS') or ''
  ninja_args += ' -d explain --quiet'
  if not allow_dry_run and re.match(r'\b-n\b', ninja_args):
    logger.warning('ignoring "-n" ')
    ninja_args = re.sub(r'\b-n\b', '', ninja_args)
  cmd = ('source build/envsetup.sh && b build' if is_bazel else
         'build/soong/soong_ui.bash --make-mode --skip-soong-tests')
  cmd += ' ' + ' '.join(targets)
  env: Mapping[str, str] = {**os.environ,
                            'NINJA_ARGS': ninja_args,
                            'TARGET_BUILD_VARIANT': 'userdebug',
                            'TARGET_PRODUCT': 'aosp_arm64'}
  logger.info(f'running {cmd}')
  p = subprocess.run(cmd,
                     capture_output=True,  # TODO(usta) use files instead
                     check=False,
                     cwd=get_top(),
                     env=env,
                     text=True,
                     shell=True)  # TODO(usta) fix when `b` needn't be sourced
  if p.returncode != 0:
    logger.critical('stdout was:\n' + str(p.stdout.strip()))
    logger.critical('stderr was:\n' + str(p.stderr.strip()))
    sys.exit(f'subprocess yielded {p.returncode}')
  # TODO(usta) make use of `ninja explain`


def noop():
  logger.debug('do nothing')


def touch(p: Path):
  def mtime():
    logger.debug(f'{p.relative_to(get_top())} '
                 f'mtime: {datetime.datetime.fromtimestamp(p.stat().st_mtime)}')

  if not p.exists():
    p.parent.mkdir(parents=True, exist_ok=True)
  else:
    mtime()
  p.touch()
  mtime()


def create_c_file():
  f = get_top().joinpath('some_directory/test.c')
  touch(f)
  with open(f, 'w') as f:
    f.write('''
#include <stdio.h>
int main(){
  printf("Hello World");
  return 0;
}
''')


cujs: list[Cuj] = [Cuj('noop', noop, noop), Cuj(
    'touch root Android.bp',
    lambda: touch(get_top().joinpath('Android.bp')),
    noop
), Cuj(
    'new empty Android.bp',
    lambda: touch(get_top().joinpath('some_directory/Android.bp')),
    lambda: shutil.rmtree(get_top().joinpath('some_directory'))
), Cuj(
    'new unreferenced c header file',
    create_c_file,
    lambda: shutil.rmtree(get_top().joinpath('some_directory'))
)]


class SmartFormatter(argparse.HelpFormatter):
  def _split_lines(self, text, width):
    if text.startswith('raw>'):
      return text[len('raw>'):].splitlines()
    return argparse.HelpFormatter._split_lines(self, text, width)


def validate_int_in_range(min: int, max: int) -> Callable[[str], int]:
  def validate(i: str) -> int:
    if min <= int(i) <= max:
      return int(i)
    raise argparse.ArgumentError(argument=None,
                                 message=f'Invalid argument: {i},'
                                         f'expected {min} <= {i} <= {max}')

  return validate


class ValidateTargets(argparse.Action):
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
  # In pseudo-code:
  # time m droid dist
  # for each cuj in cujs {
  #   make cuj relevant changes
  #   time m droid dist
  #   revert cuj relevant changes
  #   time m droid dist
  # }

  p = argparse.ArgumentParser('Build times for various CUJs',
                              formatter_class=SmartFormatter)

  cuj_list = '\n'.join([f'{i}: {cuj.name}' for i, cuj in enumerate(cujs)])
  p.add_argument('-c', '--cujs', nargs='*',
                 type=validate_int_in_range(0, len(cujs) - 1),
                 help=f'raw>The index number for the CUJ(s):\n{cuj_list}')

  p.add_argument('--repeat', type=validate_int_in_range(1, 5), default=2,
                 help='The number of times to repeat the build invocation')

  log_choices = ['FATAL', 'ERROR', 'WARN', 'INFO', 'DEBUG']  # get from logging?
  p.add_argument('-l', '--log', choices=log_choices, default='INFO',
                 help='Log level')

  p.add_argument('targets', nargs='*',
                 action=ValidateTargets,
                 help='targets to run',
                 default=['droid', 'dist'])

  args = p.parse_args()
  if args.log:
    logging.root.setLevel(args.log)
  logging.debug(args)
  if args.repeat < 0 or args.repeat > 5:
    raise argparse.ArgumentError(argument=None,
                                 message=f'repeat={args.repeat} expected ')
  global repeat_count
  repeat_count = args.repeat
  global logger
  logger = logging.getLogger('initial build')
  logger.info('START')
  build(args.targets, args.is_bazel)
  logger.info('DONE\n\n')

  for cuj in cujs:
    logger = logging.getLogger(cuj.name)
    if args.cujs and cujs.index(cuj) not in args.cujs:
      logger.debug('Ignoring this cuj')
      continue
    logger.info('START')
    logger.info('Apply change')
    cuj.do_hook()
    build(args.targets, args.is_bazel, allow_dry_run=True)
    logger.info('Revert change')
    cuj.undo_hook()
    build(args.targets, args.is_bazel, allow_dry_run=False)
    logger.info('DONE\n\n')


if __name__ == '__main__':
  main()
