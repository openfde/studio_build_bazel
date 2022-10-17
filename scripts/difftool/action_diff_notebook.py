#!/usr/bin/env python3
#
# Copyright (C) 2022 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#   http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
"""Provides useful diff information for build artifacts.

This file is intended to be used like a Jupyter notebook. Since there isn't a
one-to-one pairing between Soong intermediate artifacts and Bazel intermediate
artifacts, I've found it's easiest to automate some of the diffing while
leaving room for manual selection of what targets/artifacts to compare.

In this file, the runnable sections are separated by the `# %%` identifier, and
a compatible editor should be able to run those code blocks independently. I
used VSCode during development, but this functionality also exists in other
editors via plugins.
"""

# %%
import pathlib
import os
import subprocess

import difftool
import commands

# %%
ANDROID_CHECKOUT_PATH = "/usr/local/google/home/delmerico/android/aosp-master-with-phones"
os.chdir(ANDROID_CHECKOUT_PATH)

# %%
LUNCH_TARGET = "aosp_arm64"
subprocess.run(
    [
        "source build/envsetup.sh",
        "&&",
        f"lunch {LUNCH_TARGET}",
        "&&",
        "m bp2build --skip-soong-tests",
    ],
    shell=True,
)


# %%
def get_bazel_actions(target: str, config: str, mnemonic: str):
  return difftool.collect_commands_bazel(target, config, mnemonic)


def get_ninja_actions(lunch_target: str, target: str, mnemonic: str):
  ninja_output = difftool.collect_commands_ninja(
      pathlib.Path(f"out/combined-{lunch_target}.ninja").resolve(),
      pathlib.Path(target),
      pathlib.Path("prebuilts/build-tools/linux-x86/bin/ninja").resolve())
  return [l for l in ninja_output if mnemonic in l]


# %%
bzl_actions = get_bazel_actions(
    config="linux_x86_64",
    target="//packages/modules/adb:adb_test",
    mnemonic="CppLink",
)
ninja_actions = get_ninja_actions(
    lunch_target=LUNCH_TARGET,
    target="out/soong/.intermediates/packages/modules/adb/adb_test/linux_glibc_x86_64/adb_test",
    mnemonic="clang++",
)
bazel_link_action = bzl_actions[0]["arguments"]
ninja_link_action = ninja_actions[-1].split()

# %%
bzl_actions = get_bazel_actions(
    config="linux_x86_64",
    target="//external/libcxx:libc++_static_cpp",
    mnemonic="CppCompile",
)
ninja_actions = get_ninja_actions(
    lunch_target="aosp_arm64",
    target="out/soong/.intermediates/external/libcxx/libc++_static/linux_glibc_x86_64_static/obj/external/libcxx/src/algorithm.o",
    mnemonic="clang++",
)
bazel_link_action = bzl_actions[0]["arguments"]
ninja_link_action = ninja_actions[-1].split()

# %%
ninja_link_action = commands.expand_rsp(ninja_link_action)

bzl_rich_commands = difftool.rich_command_info(" ".join(bazel_link_action))
ninja_rich_commands = difftool.rich_command_info(" ".join(ninja_link_action))

print("Bazel args:")
print(bzl_rich_commands)
print("Soong args:")
print(ninja_rich_commands)

bzl_only = bzl_rich_commands.compare(ninja_rich_commands)
soong_only = ninja_rich_commands.compare(bzl_rich_commands)
print("In Bazel, not Soong:")
print(bzl_only)
print("In Soong, not Bazel:")
print(soong_only)

# %%
bzl_paths, _ = commands.extract_paths_from_action_args(bazel_link_action)
ninja_paths, _ = commands.extract_paths_from_action_args(ninja_link_action)
for p1, p2 in commands.match_paths(bzl_paths, ninja_paths).items():
  if p2 is None:
    print(f"NO MATCHING PATH FOR '{p1}'. DID YOU RUN m?")
    continue
  diff = difftool.file_differences(
      pathlib.Path(p1).resolve(),
      pathlib.Path(p2).resolve(),
  )
  for row in diff:
    print(row)
