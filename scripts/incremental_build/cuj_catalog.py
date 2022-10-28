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
import shutil
import uuid
from datetime import datetime
from enum import Enum
from pathlib import Path
from typing import Callable
from typing import TypeAlias

import util
from ui import BuildType
from ui import UserInput

"""
Provides some representative CUJs. If you wanted to manually run something but
would like the metrics to be collated in the summary.csv file, use 
`perf_metrics.py` as a stand-alone after your build.
"""


class BuildResult(Enum):
  SUCCESS = enum.auto()
  FAILED = enum.auto()
  TEST_FAILURE = enum.auto()


Action: TypeAlias = Callable[[], None]
Verify: TypeAlias = Callable[[UserInput], None]


def trivial_verify(_: UserInput):
  return None


@dataclasses.dataclass
class CujStep:
  verb: str
  """a human-readable description"""
  action: Action
  """any other user action"""
  verify: Verify = trivial_verify
  """
  post-build assertions, raise `AssertionError` to fail
  """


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
      raise RuntimeError(f'Directory does not exist: {p.parent}')
  logging.debug('before:' + mtime(p))
  p.touch()
  logging.debug(' after:' + mtime(p))


class InWorkspace(Enum):
  """"how should source tree path appear in the synthetic bazel workspace"""
  AsSymlink = enum.auto()
  AsFile = enum.auto()
  Omitted = enum.auto()


def verify_in_workspace(expect: InWorkspace, ws_path: Path) -> Verify:
  def test(user_input: UserInput):
    if user_input.build_type == BuildType.SOONG_ONLY:
      return  # ignore
    if not ws_path.exists():
      actual = InWorkspace.Omitted
    elif ws_path.is_symlink():
      actual = InWorkspace.AsSymlink
    else:
      actual = InWorkspace.AsFile

    if expect != actual:
      raise AssertionError(
          f'{ws_path} expected {expect.name} but got {actual.name}')

  return test


def modify_revert(p: str, text: str = None) -> CujGroup:
  file = util.get_top_dir().joinpath(p)
  if text is None:
    text = f'//BOGUS in {p} {uuid.uuid4()}\n'
  if not file.exists():
    raise RuntimeError(f'{p} does not exist')

  def add_line():
    with open(file, mode="a") as f:
      f.write(text)

  def revert():
    with open(file, mode="rb+") as f:
      # assume UTF-8
      f.seek(-len(text), io.SEEK_END)
      f.truncate()

  return CujGroup(p, [
      CujStep('modify', add_line),
      CujStep('revert', revert)
  ])


def create_delete(p: str, expect_in_ws: InWorkspace,
    text: str = None) -> CujGroup:
  file = Path(p)
  if file.is_absolute():
    raise RuntimeError(f'expected relative paths: {p}')
  if text is None:
    text = f'//BOGUS {uuid.uuid4()}\n'
  file = util.get_top_dir().joinpath(file)
  ws_path = util.get_out_dir().joinpath('soong/workspace').joinpath(p)
  missing_dirs = [f for f in file.parents if
                  not f.exists() and f.relative_to(util.get_top_dir())]
  shallowest_missing_dir = missing_dirs[-1] if len(missing_dirs) else None

  def create():
    if file.exists():
      raise RuntimeError(
          f'File {p} already exists. Interrupted an earlier run?\n'
          'TIP: `repo status` and revert changes!!!')
    touch_path(file, parents=True)
    with open(file, mode="w") as f:
      f.write(text)

  def delete():
    if shallowest_missing_dir:
      shutil.rmtree(shallowest_missing_dir)
    else:
      file.unlink(missing_ok=False)

  return CujGroup(p, [
      CujStep('create', create, verify_in_workspace(expect_in_ws, ws_path)),
      CujStep('delete', delete,
              verify_in_workspace(InWorkspace.Omitted, ws_path)),
  ])


def delete_restore(p: str, expect: InWorkspace) -> CujGroup:
  original = util.get_top_dir().joinpath(p)
  copied = util.get_out_dir().joinpath(f'{original.name}.bak')
  ws_path = util.get_out_dir().joinpath('soong/workspace').joinpath(p)
  return CujGroup(p, [
      CujStep('delete',
              action=lambda: original.rename(copied),
              verify=verify_in_workspace(InWorkspace.Omitted, ws_path)),
      CujStep('restore',
              action=lambda: copied.rename(original),
              verify=verify_in_workspace(expect, ws_path))
  ])


def _sequence(a: Verify, b: Verify) -> Verify:
  def f(user_input: UserInput):
    a(user_input)
    b(user_input)

  return f


def _kept_build_file_helper(curated_file: str, curated_content) -> (
    Verify, Verify):
  ws_file = util.get_out_dir().joinpath('soong/workspace').joinpath(
      curated_file)

  def verify_merged(user_input: UserInput):
    if user_input.build_type == BuildType.SOONG_ONLY:
      return
    with open(ws_file, "r") as f:
      for line in f:
        if line == curated_content:
          return  # found the line
      raise AssertionError(f'{curated_file} not merged in {ws_file}')

  def verify_removed(user_input: UserInput):
    if user_input.build_type == BuildType.SOONG_ONLY:
      return
    if not ws_file.exists():
      return
    with open(ws_file, "r") as f:
      for line in f:
        if line == curated_content:
          raise AssertionError(f'{curated_file} still merged in {ws_file}')

  return verify_merged, verify_removed


def modify_revert_kept_build_file(curated_file: str) -> CujGroup:
  curated_content = f'//BOGUS in BUILD {uuid.uuid4()}\n'
  cuj_group = modify_revert(curated_file, curated_content)
  (verify_merged, verify_removed) = _kept_build_file_helper(curated_file,
                                                            curated_content)

  modify_step = cuj_group.steps[0]
  revert_step = cuj_group.steps[1]

  modify_step.verify = _sequence(modify_step.verify, verify_merged)
  revert_step.verify = _sequence(revert_step.verify, verify_removed)
  return cuj_group


def create_delete_kept_build_file(curated_file: str) -> CujGroup:
  curated_content = f'//BOGUS {uuid.uuid4()}\n'
  package_dir_build_file: CujGroup = create_delete(curated_file,
                                                   InWorkspace.AsFile,
                                                   curated_content)
  (verify_merged, verify_removed) = _kept_build_file_helper(curated_file,
                                                            curated_content)

  create_step: CujStep = package_dir_build_file.steps[0]
  delete_step: CujStep = package_dir_build_file.steps[1]

  create_step.verify = _sequence(create_step.verify, verify_merged)
  delete_step.verify = _sequence(delete_step.verify, verify_removed)

  return package_dir_build_file


@functools.cache
def get_cujgroups() -> list[CujGroup]:
  dir_with_subpackage = 'bionic'
  package_dir = 'bionic/libc'
  dir_without_subpackage = 'bionic/libc/bionic'

  return [
      CujGroup('', [CujStep('no change', lambda: None)]),

      modify_revert('bionic/libc/tzcode/asctime.c'),
      modify_revert('bionic/libc/stdio/stdio.cpp'),
      modify_revert('packages/modules/adb/daemon/main.cpp'),
      modify_revert('frameworks/base/core/java/android/view/View.java'),

      modify_revert('system/extras/iotop/iotop.cpp'),

      *[create_delete(
          f'{d}/unreferenced/test.txt', InWorkspace.AsFile) for d
          in [package_dir, dir_without_subpackage, dir_with_subpackage]],

      create_delete(
          f'{dir_without_subpackage}/unreferenced.txt', InWorkspace.AsFile),
      *[create_delete(
          f'{d}/unreferenced.txt', InWorkspace.AsSymlink) for d in
          [package_dir, dir_with_subpackage]],

      create_delete('bionic/libc/tzcode/globbed.c', InWorkspace.AsFile),

      *[delete_restore(f, InWorkspace.AsSymlink) for f in [
          f'{package_dir}/version_script.txt',
          'art/artd/tests/AndroidManifest.xml']],

      modify_revert('Android.bp'),

      *[create_delete(
          f'{d}/Android.bp', InWorkspace.AsFile) for d in
          [dir_with_subpackage, dir_without_subpackage]],

      create_delete_kept_build_file("external/guava/futures/BUILD"),
      *[create_delete(
          f'{d}/BUILD.bazel', InWorkspace.Omitted) for d in
          [package_dir, dir_with_subpackage, dir_without_subpackage]],
      modify_revert_kept_build_file('external/protobuf/BUILD.bazel'),
      modify_revert(f'{package_dir}/BUILD'),
      delete_restore(f'{package_dir}/BUILD', InWorkspace.AsFile),
  ]
