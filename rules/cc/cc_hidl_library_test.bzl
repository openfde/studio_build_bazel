"""Copyright (C) 2022 The Android Open Source Project

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

     http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
"""

load("@bazel_skylib//lib:paths.bzl", "paths")
load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load("//build/bazel/rules/hidl:hidl_interface.bzl", "INTERFACE_SUFFIX")
load("//build/bazel/rules/hidl:hidl_library.bzl", "hidl_library")
load(":cc_hidl_library.bzl", "cc_hidl_library", "CC_HEADER_SUFFIX", "CC_SOURCE_SUFFIX")
load("//build/bazel/rules:hidl_file_utils.bzl", "TYPE_HEADER_PREFIXES", "INTERFACE_HEADER_PREFIXES")

PACKAGE_ROOT = "build/bazel/rules/cc"
SRC_TYPE_NAME = "types.hal"
SRC_INTERFACE_NAME = "IAbc.hal"
SRC_TYPE_NAME_DEP = "types_dep.hal"
SRC_INTERFACE_NAME_DEP = "IAbc_dep.hal"
ROOT = "android.hardware"
ROOT_INTERFACE_FILE = "//hardware/interfaces:current.txt"
ROOT_DEP = "android.hidl"
ROOT_INTERFACE_FILE_DEP = "//system/libhidl/transport:current.txt"
HIDL_GEN = "prebuilts/build-tools/linux-x86/bin/hidl-gen"
INTERFACE_PACKAGE_NAME = "android.hardware.abc"
INTERFACE_VERSION = "1.1"
INTERFACE_PACKAGE_PATH = paths.join(PACKAGE_ROOT, INTERFACE_PACKAGE_NAME.replace(".", "/"), INTERFACE_VERSION)

def _cc_code_gen_test_impl(ctx):
    env = analysistest.begin(ctx)
    target_under_test = analysistest.target_under_test(env)
    actions = analysistest.target_actions(env)
    header_gen_actions = [a for a in actions if a.mnemonic == "HidlGenCcHeader"]
    asserts.true(
        env,
        len(header_gen_actions) == 1,
        "Cc header gen action not found: %s" % actions,
    )

    header_gen_action = header_gen_actions[0]

    asserts.equals(
        env,
        expected = sorted([
            paths.join(PACKAGE_ROOT, SRC_TYPE_NAME),
            paths.join(PACKAGE_ROOT, SRC_INTERFACE_NAME),
            paths.join(PACKAGE_ROOT, SRC_TYPE_NAME_DEP),
            paths.join(PACKAGE_ROOT, SRC_INTERFACE_NAME_DEP),
            ROOT_INTERFACE_FILE.removeprefix("//").replace(":", "/"),
            ROOT_INTERFACE_FILE_DEP.removeprefix("//").replace(":", "/"),
            paths.join(HIDL_GEN),
        ]),
        actual = sorted([
            file.short_path for file in
            header_gen_action.inputs.to_list()
        ]),
    )

    asserts.equals(
        env,
        expected = sorted(
            [paths.join(INTERFACE_PACKAGE_PATH, prefix + SRC_TYPE_NAME.removesuffix(".hal") + ".h")
            for prefix in TYPE_HEADER_PREFIXES] +
            [paths.join(INTERFACE_PACKAGE_PATH, prefix + SRC_INTERFACE_NAME.removeprefix("I").removesuffix(".hal") + ".h")
            for prefix in INTERFACE_HEADER_PREFIXES]
        ),
        actual = sorted([
            file.short_path for file in
            header_gen_action.outputs.to_list()
        ]),
    )

    cmd = header_gen_action.argv
    asserts.true(
        env,
        HIDL_GEN == cmd[0],
        "hidl-gen is not called: %s" % cmd,
    )

    asserts.true(
        env,
        "-R" in cmd,
        "Calling hidl-gen without -R: %s" % cmd,
    )

    index = cmd.index("-p")
    asserts.true(
        env,
        index > 0,
        "Calling hidl-gen without -p: %s" % cmd,
    )

    asserts.true(
        env,
        cmd[index + 1] == ".",
        ". needs to follow -p: %s" % cmd,
    )

    index = cmd.index("-o")
    asserts.true(
        env,
        index > 0,
        "Calling hidl-gen without -o: %s" % cmd,
    )

    asserts.true(
        env,
        cmd[index + 1].rfind(PACKAGE_ROOT) > 0,
        "Incorrect output path: %s" % cmd,
    )

    index = cmd.index("-L")
    asserts.true(
        env,
        index > 0,
        "Calling hidl-gen without -L: %s" % cmd,
    )

    asserts.true(
        env,
        cmd[index + 1] == "c++-headers",
        "Incorrect language: %s" % cmd,
    )

    roots = []
    cmd_len = len(cmd)
    for i in range(cmd_len):
        if cmd[i] == "-r":
            roots.append(cmd[i + 1])

    asserts.equals(
        env,
        expected = sorted([
            ROOT + ":" + ROOT_INTERFACE_FILE.removeprefix("//").removesuffix(":current.txt"),
            ROOT_DEP + ":" + ROOT_INTERFACE_FILE_DEP.removeprefix("//").removesuffix(":current.txt")
        ]),
        actual = sorted(roots),
    )

    asserts.true(
        env,
        cmd[cmd_len - 1] == INTERFACE_PACKAGE_NAME + "@" + INTERFACE_VERSION,
        "The last arg should be the FQ name of the interface: %s" % cmd,
    )

    print(header_gen_action.argv)

    return analysistest.end(env)

cc_code_gen_test = analysistest.make(
    _cc_code_gen_test_impl,
)

def _test_cc_code_gen():
    cc_name = INTERFACE_PACKAGE_NAME + "@" + INTERFACE_VERSION
    interface_name = "cc_code_gen" + INTERFACE_SUFFIX
    test_name = "cc_code_gen_test"
    dep_name = "android.hidl.base@1.0"
    interface_dep_name = dep_name + INTERFACE_SUFFIX

    hidl_library(
        name = interface_dep_name,
        root = ROOT_DEP,
        root_interface_file = ROOT_INTERFACE_FILE_DEP,
        fq_name = dep_name,
        srcs = [
            SRC_TYPE_NAME_DEP,
            SRC_INTERFACE_NAME_DEP,
        ],
    )

    hidl_library(
        name = interface_name,
        deps = [interface_dep_name],
        root = ROOT,
        root_interface_file = ROOT_INTERFACE_FILE,
        fq_name = cc_name,
        srcs = [
            SRC_TYPE_NAME,
            SRC_INTERFACE_NAME,
        ],
    )

    cc_hidl_library(
        name = cc_name,
        interface = interface_name,
        deps = [dep_name],
    )

    cc_code_gen_test(
        name = test_name,
        target_under_test = cc_name + CC_HEADER_SUFFIX,
    )

    return test_name

def cc_hidl_library_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _test_cc_code_gen(),
        ]
    )