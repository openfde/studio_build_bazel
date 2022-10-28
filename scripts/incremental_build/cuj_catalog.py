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
import glob
import io
import logging
import os
import shutil
import textwrap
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


def de_src(p: Path) -> str:
  return str(p.relative_to(util.get_top_dir()))


def src(p: str) -> Path:
  return util.get_top_dir().joinpath(p)


def ws_counterpart(p: Path) -> Path:
  return util.get_out_dir().joinpath('soong/workspace').joinpath(de_src(p))


def modify_revert(file: Path, text: str = None) -> CujGroup:
  if text is None:
    text = f'//BOGUS in {file} {uuid.uuid4()}\n'
  if not file.exists():
    raise RuntimeError(f'{file} does not exist')

  def add_line():
    with open(file, mode="a") as f:
      f.write(text)

  def revert():
    with open(file, mode="rb+") as f:
      # assume UTF-8
      f.seek(-len(text), io.SEEK_END)
      f.truncate()

  return CujGroup(de_src(file), [
      CujStep('modify', add_line),
      CujStep('revert', revert)
  ])


def create_delete(file: Path, expect_in_ws: InWorkspace,
    text: str = None) -> CujGroup:
  if text is None:
    text = f'//BOGUS {uuid.uuid4()}\n'
  ws_path = ws_counterpart(file)
  missing_dirs = [f for f in file.parents if not f.exists()]
  shallowest_missing_dir = missing_dirs[-1] if len(missing_dirs) else None

  def create():
    if file.exists():
      raise RuntimeError(
          f'File {file} already exists. Interrupted an earlier run?\n'
          'TIP: `repo status` and revert changes!!!')
    touch_path(file, parents=True)
    with open(file, mode="w") as f:
      f.write(text)

  def delete():
    if shallowest_missing_dir:
      shutil.rmtree(shallowest_missing_dir)
    else:
      file.unlink(missing_ok=False)

  return CujGroup(de_src(file), [
      CujStep('create', create,
              verify_in_workspace(expect_in_ws, ws_path)),
      CujStep('delete', delete,
              verify_in_workspace(InWorkspace.Omitted, ws_path)),
  ])


def create_delete_android_bp(d: Path) -> CujGroup:
  # using license module type because it is always bp2build-converted
  license_text = textwrap.dedent(f'''
  license {{
    name: "license-{uuid.uuid4()}",
    license_kinds: ["SPDX-license-identifier-Apache-2.0"]
  }}
  ''')
  return create_delete(d.joinpath('Android.bp'),
                       InWorkspace.AsSymlink,
                       license_text)


def delete_restore(original: Path, expect: InWorkspace) -> CujGroup:
  copied = util.get_out_dir().joinpath(f'{original.name}.bak')
  ws_path = ws_counterpart(original)
  return CujGroup(de_src(original), [
      CujStep('delete',
              lambda: original.rename(copied),
              verify_in_workspace(InWorkspace.Omitted, ws_path)),
      CujStep('restore',
              lambda: copied.rename(original),
              verify_in_workspace(expect, ws_path))
  ])


def _sequence(a: Verify, b: Verify) -> Verify:
  def f(user_input: UserInput):
    a(user_input)
    b(user_input)

  return f


def _kept_build_file_helper(curated_file: Path, curated_content) -> (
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


def modify_revert_kept_build_file(curated_file: Path) -> CujGroup:
  curated_content = f'//BOGUS in BUILD {uuid.uuid4()}\n'
  cuj_group = modify_revert(curated_file, curated_content)
  (verify_merged, verify_removed) = _kept_build_file_helper(curated_file,
                                                            curated_content)

  modify_step = cuj_group.steps[0]
  revert_step = cuj_group.steps[1]

  modify_step.verify = _sequence(modify_step.verify, verify_merged)
  revert_step.verify = _sequence(revert_step.verify, verify_removed)
  return cuj_group


def create_delete_kept_build_file(curated_file: Path) -> CujGroup:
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


def any_file(pattern: str, root: Path = None) -> Path:
  if pattern.startswith('!'):
    raise RuntimeError(f'provide a filename instead of {pattern}')
  d, files = _any_match(util.get_top_dir() if root is None else root, pattern)
  files = [d.joinpath(f) for f in files]
  try:
    file = next(f for f in files if f.is_file())
    return file
  except StopIteration:
    raise RuntimeError(f'no file matched {pattern}')


def any_dir(*patterns: str) -> Path:
  d, _ = _any_match(util.get_top_dir(), *patterns)
  return d


@functools.cache
def _any_match(root: Path, *patterns: str) -> (Path, list[str]):
  """
  :param patterns glob pattern to match or unmatch if starting with "!"
  :param root the first directory to start searching from
  :returns the dir and sub-paths matching the pattern
  """
  bfs: list[Path] = [root]
  while len(bfs) > 0:
    first = bfs.pop(0)
    if util.is_git_repo(first):
      matches: list[str] = []
      for pattern in patterns:
        negate = pattern.startswith('!')
        if negate:
          pattern = pattern.removeprefix('!')
        try:
          found_match = next(
              glob.iglob(pattern, root_dir=first, recursive=True))
        except StopIteration:
          found_match = None
        if negate and found_match is not None:
          break
        if not negate:
          if found_match is None:
            break
          else:
            matches.append(found_match)
      else:
        return Path(first), matches

    def should_visit(c: os.DirEntry) -> bool:
      return c.is_dir() and not (c.is_symlink() or
                                 '.' in c.name or
                                 'test' in c.name or
                                 Path(c.path) == util.get_out_dir())

    children = [Path(c.path) for c in os.scandir(first) if should_visit(c)]
    children.sort()
    bfs.extend(children)
  raise RuntimeError(f'No suitable directory for {patterns}')


NON_LEAF = '*/*'
LEAF = '!*/*'
PKG = ['Android.bp', '!BUILD', '!BUILD.bazel']
NON_PKG = ['!Android.bp', '!BUILD', '!BUILD.bazel']


@functools.cache
def get_cujgroups() -> list[CujGroup]:
  # we are choosing "package" directories that have Android.bp but
  # not BUILD nor BUILD.bazel because
  # we can't tell if ShouldKeepExistingBuildFile would be True or not
  pkg, p_why = _any_match(util.get_top_dir(), NON_LEAF, *PKG)
  leaf_pkg = any_dir(LEAF, *PKG)
  leaf_non_pkg = any_dir(LEAF, *NON_PKG)
  ancestor, a_why = _any_match(util.get_top_dir(), *NON_PKG, '*/**/Android.bp')
  pkg_free = any_dir(NON_LEAF, '!**/Android.bp', '!**/BUILD', '!**/BUILD.bazel')
  logging.info(textwrap.dedent(f'''Choosing:
           package: {de_src(pkg)} has Android.bp and sub-dirs {p_why}
  package ancestor: {de_src(ancestor)} has Android.bp in a descendent {a_why}
    package devoid: {de_src(pkg_free)} has no Android.bp under its tree
      leaf package: {de_src(leaf_pkg)} has Android.bp but no sub-dirs
  leaf non-package: {de_src(leaf_non_pkg)} has neither Android.bp nor sub-dirs
  '''))
  return [
      CujGroup('', [CujStep('no change', lambda: None)]),

      modify_revert(src('bionic/libc/tzcode/asctime.c')),
      modify_revert(src('bionic/libc/stdio/stdio.cpp')),
      modify_revert(src('packages/modules/adb/daemon/main.cpp')),
      modify_revert(src('frameworks/base/core/java/android/view/View.java')),

      *[create_delete(d.joinpath('unreferenced/t.txt'), InWorkspace.AsFile) for
        d in [
            pkg,
            ancestor,
            pkg_free,
            leaf_pkg,
            leaf_non_pkg
        ]],

      *[create_delete(d.joinpath('unreferenced.txt'), InWorkspace.AsSymlink) for
        d in [
            ancestor,
            pkg,
            leaf_pkg,
        ]],
      *[create_delete(d.joinpath('unreferenced.txt'), InWorkspace.AsFile) for d
        in [
            pkg_free,
            leaf_non_pkg
        ]],

      create_delete(src('bionic/libc/tzcode/globbed.c'), InWorkspace.AsFile),

      *[delete_restore(f, InWorkspace.AsSymlink) for f in [
          any_file('version_script.txt'),
          any_file('AndroidManifest.xml')]],

      modify_revert(src('Android.bp')),

      *[create_delete_android_bp(d) for d in
        [ancestor, pkg_free, leaf_non_pkg]],

      *[create_delete(d.joinpath('BUILD.bazel'), InWorkspace.Omitted) for d in [
          ancestor,
          pkg_free,
          leaf_non_pkg
      ]],
      # for pkg and leaf_pkg, BUILD.bazel will be created
      # but BUILD will be either merged or ignored
      *[create_delete(d.joinpath('BUILD'), InWorkspace.Omitted) for d in [
          pkg,
          leaf_pkg,
      ]],

      # external/guava Bp2BuildKeepExistingBuildFile set True(recursive)
      create_delete_kept_build_file(any_file('BUILD', src('external/guava'))),
      modify_revert_kept_build_file(src('external/protobuf/BUILD.bazel')),
      # bionic doesn't have Bp2BuildKeepExistingBuildFile set True
      modify_revert(any_file('BUILD', src('bionic'))),
  ]
