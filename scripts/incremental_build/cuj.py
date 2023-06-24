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
import dataclasses
import enum
import io
import logging
import os
import shutil
import tempfile
import uuid
from pathlib import Path
from typing import Callable
from typing import Optional
from typing import TypeAlias

import util
from util import BuildType

Action: TypeAlias = Callable[[], None]
Verifier: TypeAlias = Callable[[], None]


def de_src(p: Path) -> str:
    return str(p.relative_to(util.get_top_dir()))


def src(p: str) -> Path:
    return util.get_top_dir().joinpath(p)


class InWorkspace(enum.Enum):
    """For a given file in the source tree, the counterpart in the symlink forest
    could be one of these kinds.
    """

    SYMLINK = enum.auto()
    NOT_UNDER_SYMLINK = enum.auto()
    UNDER_SYMLINK = enum.auto()
    OMISSION = enum.auto()

    @staticmethod
    def ws_counterpart(src_path: Path) -> Path:
        return util.get_out_dir().joinpath("soong/workspace").joinpath(de_src(src_path))

    def verifier(self, src_path: Path) -> Verifier:
        @skip_for(BuildType.SOONG_ONLY)
        def f():
            ws_path = InWorkspace.ws_counterpart(src_path)
            actual: InWorkspace | None = None
            if ws_path.is_symlink():
                actual = InWorkspace.SYMLINK
                if not ws_path.exists():
                    logging.warning("Dangling symlink %s", ws_path)
            elif not ws_path.exists():
                actual = InWorkspace.OMISSION
            else:
                for p in ws_path.parents:
                    if not p.is_relative_to(util.get_out_dir()):
                        actual = InWorkspace.NOT_UNDER_SYMLINK
                        break
                    if p.is_symlink():
                        actual = InWorkspace.UNDER_SYMLINK
                        break

            if self != actual:
                raise AssertionError(
                    f"{ws_path} expected {self.name} but got {actual.name}"
                )
            logging.info(f"VERIFIED {de_src(ws_path)} {self.name}")

        return f


def skip_for(*build_types: util.BuildType):
    def decorator(func: Callable[[], any]) -> Callable[[], any]:
        def wrapper():
            if util.CURRENT_BUILD_TYPE not in build_types:
                return func()

        return wrapper

    return decorator


@skip_for(BuildType.SOONG_ONLY)
def verify_symlink_forest_has_only_symlink_leaves():
    """Verifies that symlink forest has only symlinks or directories but no
    files except for merged BUILD.bazel files"""

    top_in_ws = InWorkspace.ws_counterpart(util.get_top_dir())

    for root, _, files in os.walk(top_in_ws, topdown=True, followlinks=False):
        for file in files:
            if file == "symlink_forest_version" and top_in_ws.samefile(root):
                continue
            f = Path(root).joinpath(file)
            if file != "BUILD.bazel" and not f.is_symlink():
                raise AssertionError(f"{f} unexpected in symlink forest")

    logging.info("VERIFIED Symlink Forest has no real files except BUILD.bazel")


@dataclasses.dataclass(frozen=True)
class CujStep:
    verb: str
    """a human-readable description"""
    apply_change: Action
    """user action(s) that are performed prior to a build attempt"""
    verify: Verifier = verify_symlink_forest_has_only_symlink_leaves
    """post-build assertions, i.e. tests.
  Should raise `Exception` for failures.
  """


@dataclasses.dataclass(frozen=True)
class CujGroup:
    """A sequence of steps to be performed, such that at the end of all steps the
    initial state of the source tree is attained.
    NO attempt is made to achieve atomicity programmatically. It is left as the
    responsibility of the user.
    """

    description: str
    steps: list[CujStep]

    def __str__(self) -> str:
        if len(self.steps) < 2:
            return f"{self.steps[0].verb} {self.description}".strip()
        return " ".join(
            [
                f'({chr(ord("a") + i)}) {step.verb} {self.description}'.strip()
                for i, step in enumerate(self.steps)
            ]
        )


def sequence(*vs: Callable[[], None]) -> Callable[[], None]:
    def f():
        for v in vs:
            v()

    return f


def modify_revert(file: Path, text: Optional[str] = None) -> CujGroup:
    """
    :param file: the file to be modified and reverted
    :param text: the text to be appended to the file to modify it
    :return: A pair of CujSteps, where the first modifies the file and the
    second reverts the modification
    """
    if text is None:
        text = f"//BOGUS {uuid.uuid4()}\n"
    if not file.exists():
        raise RuntimeError(f"{file} does not exist")

    def add_line():
        with open(file, mode="a") as f:
            f.write(text)

    def revert():
        with open(file, mode="rb+") as f:
            # assume UTF-8
            f.seek(-len(text), io.SEEK_END)
            f.truncate()

    return CujGroup(
        de_src(file), [CujStep("modify", add_line), CujStep("revert", revert)]
    )


def create_delete(file: Path, ws: InWorkspace, text: Optional[str] = None) -> CujGroup:
    """
    :param file: the file to be created and deleted
    :param ws: the expectation for the counterpart file in symlink
    forest (aka the synthetic bazel workspace) when its created
    :param text: the content of the file
    :return: A pair of CujSteps, where the fist creates the file and the
    second deletes it
    """
    if text is None:
        text = f"//Test File: safe to delete {uuid.uuid4()}\n"
    missing_dirs = [f for f in file.parents if not f.exists()]
    shallowest_missing_dir = missing_dirs[-1] if len(missing_dirs) else None

    def create():
        if file.exists():
            raise RuntimeError(
                f"File {file} already exists. Interrupted an earlier run?\n"
                "TIP: `repo status` and revert changes!!!"
            )
        file.parent.mkdir(parents=True, exist_ok=True)
        file.touch(exist_ok=False)
        with open(file, mode="w") as f:
            f.write(text)

    def delete():
        if shallowest_missing_dir:
            shutil.rmtree(shallowest_missing_dir)
        else:
            file.unlink(missing_ok=False)

    return CujGroup(
        de_src(file),
        [
            CujStep("create", create, ws.verifier(file)),
            CujStep("delete", delete, InWorkspace.OMISSION.verifier(file)),
        ],
    )


def create_delete_bp(bp_file: Path) -> CujGroup:
    """
    This is basically the same as "create_delete" but with canned content for
    an Android.bp file.
    """
    return create_delete(
        bp_file,
        InWorkspace.SYMLINK,
        'filegroup { name: "test-bogus-filegroup", srcs: ["**/*.md"] }',
    )


def delete_restore(original: Path, ws: InWorkspace) -> CujGroup:
    """
    :param original: The file to be deleted then restored
    :param ws: When restored, expectation for the file's counterpart in the
    symlink forest (aka synthetic bazel workspace)
    :return: A pair of CujSteps, where the first deletes a file and the second
    restores it
    """
    tempdir = Path(tempfile.gettempdir())
    if tempdir.is_relative_to(util.get_top_dir()):
        raise SystemExit(f"Temp dir {tempdir} is under source tree")
    if tempdir.is_relative_to(util.get_out_dir()):
        raise SystemExit(
            f"Temp dir {tempdir} is under " f"OUT dir {util.get_out_dir()}"
        )
    copied = tempdir.joinpath(f"{original.name}-{uuid.uuid4()}.bak")

    def move_to_tempdir_to_mimic_deletion():
        logging.warning("MOVING %s TO %s", de_src(original), copied)
        original.rename(copied)

    return CujGroup(
        de_src(original),
        [
            CujStep(
                "delete",
                move_to_tempdir_to_mimic_deletion,
                InWorkspace.OMISSION.verifier(original),
            ),
            CujStep("restore", lambda: copied.rename(original), ws.verifier(original)),
        ],
    )
