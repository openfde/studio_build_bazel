<<<<<<< PATCH SET (d6f702 Temporary commit to share changes)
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
import os

ANDROID_CHECKOUT_PATH = "/usr/local/google/home/alexmarquez/aosp-master-with-phones"
os.chdir(ANDROID_CHECKOUT_PATH)

# %%
import pathlib
import subprocess

os.chdir(ANDROID_CHECKOUT_PATH + "/" + "build/bazel/scripts/difftool")
import difftool
import commands
import importlib

# Python doesn't reload packages that have already been imported unless you
# use importlib to explicitly reload them
importlib.reload(difftool)
importlib.reload(commands)
os.chdir(ANDROID_CHECKOUT_PATH)

# %%
# This requires USE_RBE=false to run correctly, so make sure to run
# ``USE_RBE=false m nothing` to build a compatible ninja file.
LUNCH_TARGET = "aosp_arm64"
subprocess.run([
    "build/soong/soong_ui.bash",
    "--make-mode",
    "USE_RBE=false",
    "TARGET_PRODUCT="+LUNCH_TARGET,
    "TARGET_BUILD_VARIANT=eng",
    "--skip-soong-tests",
    "bp2build",
])


get_bazel_actions = difftool.collect_commands_bazel
def get_ninja_actions(lunch_target: str, target: str, mnemonic: str):
  ninja_output = difftool.collect_commands_ninja(
      pathlib.Path(f"out/combined-"+lunch_target+".ninja").resolve(),
      pathlib.Path(target),
      pathlib.Path("prebuilts/build-tools/linux-x86/bin/ninja").resolve())
  return [l for l in ninja_output if mnemonic in l]

"""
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
    target="//packages/modules/adb:adb_test__internal_root_cpp",
    mnemonic="CppCompile",
)
ninja_actions = get_ninja_actions(
    lunch_target="aosp_arm64",
    target="out/soong/.intermediates/packages/modules/adb/adb_test/linux_glibc_x86_64/obj/packages/modules/adb/adb_io_test.o",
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
"""

targets = (
"//bionic/libc:libc_unstripped",
"out/soong/.intermediates/bionic/libc/libc/android_arm64_armv8-a_shared_current/libc.so",
)

# %%
bzl_actions = get_bazel_actions(
    config="linux_bionic_arm64",
    #config="android",
    target=targets[0],
    mnemonic="CppLink",
)
#print("Bazel actions:\n" + str(bzl_actions))
ninja_actions = get_ninja_actions(
    lunch_target=LUNCH_TARGET,
    target=targets[1],
    mnemonic="clang++",
)
#print("Ninja actions:\n" + str(ninja_actions))
bazel_link_action = bzl_actions[0]["arguments"]
ninja_link_action = ninja_actions[-1].split()

# %%
ninja_link_action = commands.expand_rsp(ninja_link_action)

bzl_rich_commands = difftool.rich_command_info(" ".join(bazel_link_action))
ninja_rich_commands = difftool.rich_command_info(" ".join(ninja_link_action))

print("\nBazel args:")
print(" \\\n\t".join([bzl_rich_commands.tool] + bzl_rich_commands.args))
print("\nSoong args:")
print(" \\\n\t".join([ninja_rich_commands.tool] + ninja_rich_commands.args))

bzl_only = bzl_rich_commands.compare(ninja_rich_commands)
soong_only = ninja_rich_commands.compare(bzl_rich_commands)
print("\nIn Bazel, not Soong:")
print(bzl_only)
print("\nIn Soong, not Bazel:")
print(soong_only)

# %%
bzl_paths, _ = commands.extract_paths_from_action_args(bazel_link_action)
ninja_paths, _ = commands.extract_paths_from_action_args(ninja_link_action)
unmatched_paths = []
for p1, p2 in commands.match_paths(bzl_paths, ninja_paths).items():
  if p2 is None:
    unmatched_paths.append(p1)
    continue
  diff = difftool.file_differences(
      pathlib.Path(p1).resolve(),
      pathlib.Path(p2).resolve(),
      level=difftool.DiffLevel.FINE,
  )
  for row in diff:
    print(row)
if unmatched_paths:
  # Since the test for file paths looks for existing files, this matching won't
  # work if the Soong artifacts don't exist.
  print("Found some Bazel paths that didn't have a good match in Soong " +
        "intermediates. Did you run `m`?")
  print("Unmatched paths:")
  for i in unmatched_paths:
    print("\t" + i)
=======
>>>>>>> BASE      (c4b136 Merge "Add optional file arg to dump the contents of printpr)
