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

import dataclasses
import enum
import functools
import io
import logging
import os
import shutil
from datetime import datetime
from enum import Enum
from pathlib import Path
from typing import Callable
from typing import Final

import util
from ui import UserInput
from ui import BuildType

"""
Provides some representative CUJs. If you wanted to manually run something but
would like the metrics to be collated in the summary.csv file, use 
`perf_metrics.py` as a stand-alone after your build.
"""


class BuildResult(Enum):
  SUCCESS = enum.auto()
  FAILED = enum.auto()
  TEST_FAILURE = enum.auto()


@dataclasses.dataclass
class CujStep:
  """
  verb is a human-readable description
  action is a change made to the source tree or any other user action
  test is post-build assertions you want to make
  """
  verb: str
  action: Callable[[], None]
  test: Callable[[UserInput], bool] = lambda _: True


@dataclasses.dataclass(frozen=True)
class CujGroup:
  """
  A sequence of steps to be performed all or none.
  NO attempt is made to achieve atomicity, it's user responsibility.
  """
  description: str
  steps: list[CujStep]

  def __str__(self) -> str:
    if len(self.steps) < 2:
      return f'{self.steps[0].verb} {self.description}'
    steps_str = ' '.join(
        [f'({chr(ord("a") + i)}) {step.verb}' for i, step in
         enumerate(self.steps)])
    return f'{steps_str} {self.description}'


def mtime(p: Path) -> str:
  """stat `p` to provide its Modify timestamp in a log-friendly format"""
  if p.exists():
    ts = datetime.fromtimestamp(p.stat().st_mtime)
    return f'mtime({p.name})= {ts}'
  else:
    return f'{p.name} does not exist'


def touch_path(p: Path, parents: bool = False):
  """
  Used as an approximation for file edits in CUJs.
  This works because Ninja determines freshness based on Modify timestamp.
  :param p: file to be `touch`-ed
  :param parents: if true, create the parent directories as needed
  """

  if not p.parent.exists():
    if parents:
      p.parent.mkdir(parents=True, exist_ok=True)
    else:
      raise SystemExit(f'Directory does not exist: {p.parent}')
  logging.debug('before:' + mtime(p))
  p.touch()
  logging.debug(' after:' + mtime(p))


class InWorkspace(Enum):
  """"how should source tree path appear in the synthetic bazel workspace"""
  AsSymlink = enum.auto()
  AsFile = enum.auto()
  Omitted = enum.auto()


def verify_in_workspace(expect: InWorkspace, ws_path: Path) -> Callable[
  [UserInput], bool]:
  def test(user_input: UserInput):
    if user_input.build_type == BuildType.SOONG_ONLY:
      return True  # ignore
    if not ws_path.exists():
      actual = InWorkspace.Omitted
    elif ws_path.is_symlink():
      actual = InWorkspace.AsSymlink
    else:
      actual = InWorkspace.AsFile

    if expect != actual:
      logging.error('%s was expected %s but got %s',
                    ws_path.relative_to(util.get_top_dir()), expect.name,
                    actual.name)
    return expect == actual

  return test


def touch(p: str) -> CujStep:
  file = util.get_top_dir().joinpath(p)
  return CujStep('touch', lambda: touch_path(file))


def create_and_delete(p: str, content: str, expect: InWorkspace) -> CujGroup:
  file = Path(p)
  if file.is_absolute():
    raise SystemExit(f'expected relative paths: {p}')
  file = util.get_top_dir().joinpath(file)
  ws_path = util.get_out_dir().joinpath('soong/workspace').joinpath(p)
  missing_dirs = [f for f in file.parents if
                  not f.exists() and f.relative_to(util.get_top_dir())]
  shallowest_missing_dir = missing_dirs[-1] if len(missing_dirs) else None

  def create():
    if file.exists():
      raise SystemExit(
          f'File {p} already exists. Interrupted an earlier run?\n'
          f'TIP: `repo status` and revert changes!!!')
    touch_path(file, parents=True)
    with open(file, mode="w") as f:
      f.write(content)

  def delete():
    if shallowest_missing_dir:
      shutil.rmtree(shallowest_missing_dir)
    else:
      file.unlink(missing_ok=False)

  return CujGroup(description=p, steps=[
      CujStep('create', create, verify_in_workspace(expect, ws_path)),
      CujStep('delete', delete, lambda _: not ws_path.exists()),
  ])


def touch_delete_restore(p: str, expect: InWorkspace) -> CujGroup:
  original = util.get_top_dir().joinpath(p)
  copied = util.get_out_dir().joinpath(f'{original.name}.bak')
  ws_path = util.get_out_dir().joinpath('soong/workspace').joinpath(p)

  return CujGroup(
      description=p,
      steps=[
          CujStep('touch', action=lambda: touch_path(original)),
          CujStep('delete',
                  action=lambda: original.rename(copied),
                  test=lambda _: not ws_path.exists()),
          CujStep('restore',
                  action=lambda: copied.rename(original),
                  test=verify_in_workspace(expect, ws_path))
      ])


def build_bazel_merger(file: str) -> CujGroup:
  existing = util.get_top_dir().joinpath(file)
  merged = util.get_out_dir().joinpath('soong/workspace').joinpath(file)
  bogus: Final[str] = f'//BOGUS this line added by {__file__} ' \
                      f'for testing on {datetime.now()}\n'

  def add_line():
    with open(existing, mode="a") as ef:
      ef.write(bogus)

  def revert():
    with open(existing, mode="rb+") as ef:
      #  assume UTF-8
      ef.seek(-len(bogus), io.SEEK_END)
      ef.truncate()

  def verify() -> bool:
    with open(existing, mode="rb") as ef:
      if not merged.exists():
        return False
      with open(merged, mode="rb") as mf:
        size = os.stat(existing).st_size
        mf.seek(-size, io.SEEK_END)
        while ef.tell() != size:
          l1 = mf.readline()
          l2 = ef.readline()
          if l1 != l2:
            return False
    return True

  return CujGroup(
      description=file,
      steps=[
          CujStep('modify', add_line, verify),
          CujStep('revert', revert, verify),
      ])


def handle_new_build_file(package_dir: str, expect_merger=True) -> CujGroup:
  handwritten_content = \
    f'//Bp2BuildKeepExistingBuildFile[{package_dir}] = {expect_merger}'
  package_dir_build_file: CujGroup = create_and_delete(
      f'{package_dir}/BUILD',
      handwritten_content,
      InWorkspace.Omitted)

  def verify(user_input):
    if user_input.build_type == BuildType.SOONG_ONLY:
      return True
    ws_file = util.get_out_dir().joinpath('soong/workspace').joinpath(
        package_dir).joinpath('BUILD.bazel')
    with open(ws_file, "r") as f:
      for line in f:
        if line == handwritten_content:
          if expect_merger:
            return True
          else:
            return False
    return not expect_merger

  package_dir_build_file.steps[1].test = verify
  return package_dir_build_file


@functools.cache
def get_cujgroups() -> list[CujGroup]:
  dir_with_subpackage = 'bionic'
  package_dir = 'bionic/libc'
  dir_without_subpackage = 'bionic/libc/bionic'

  return [
      CujGroup('', [CujStep('no change', lambda: None)]),

      CujGroup('globbed bionic/libc/tzcode/asctime.c',
               [touch('bionic/libc/tzcode/asctime.c')]),
      CujGroup('stdio.cpp', [touch('bionic/libc/stdio/stdio.cpp')]),
      CujGroup('adbd main.cpp',
               [touch('packages/modules/adb/daemon/main.cpp')]),
      CujGroup('View.java',
               [touch('frameworks/base/core/java/android/view/View.java')]),

      *[CujGroup(f'{d} dir', [touch(d)]) for d in
        [package_dir, dir_without_subpackage, dir_with_subpackage]],

      *[create_and_delete(f'{d}/unreferenced/test.txt', 'safe to delete',
                          InWorkspace.AsFile) for d
        in [package_dir, dir_without_subpackage, dir_with_subpackage]],

      create_and_delete(f'{dir_without_subpackage}/unreferenced.txt',
                        'safe to delete',
                        InWorkspace.AsFile),
      *[create_and_delete(f'{d}/unreferenced.txt', 'safe to delete',
                          InWorkspace.AsSymlink) for d in
        [package_dir, dir_with_subpackage]],

      create_and_delete('bionic/libc/tzcode/globbed.c', '// safe to delete',
                        InWorkspace.AsFile),

      *[touch_delete_restore(f, InWorkspace.AsSymlink) for f in
        [f'{package_dir}/version_script.txt',
         'art/artd/tests/AndroidManifest.xml']],

      CujGroup('root Android.bp', [touch('Android.bp')]),

      *[create_and_delete(f'{d}/Android.bp', '//safe to delete',
                          InWorkspace.AsFile) for d in
        [dir_with_subpackage, dir_without_subpackage]],

      handle_new_build_file(package_dir, expect_merger=False),
      handle_new_build_file("external/guava/futures", expect_merger=True),
      *[create_and_delete(f'{d}/BUILD.bazel',
                          '//TEST FILE: Not in Bp2BuildKeepExistingBuildFile',
                          InWorkspace.Omitted) for d in
        [dir_with_subpackage, dir_without_subpackage]],

      build_bazel_merger('external/protobuf/BUILD.bazel'),

      touch_delete_restore(f'{package_dir}/BUILD',
                           InWorkspace.AsFile),
  ]
