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

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load(":cc_prebuilt_binary.bzl", "cc_prebuilt_binary")
load(":stripped_cc_common.bzl", "needs_strip")

def _cc_prebuilt_binary_test_impl(ctx):
    env = analysistest.begin(ctx)
    tut = analysistest.target_under_test(env)
    actions = analysistest.target_actions(env)
    mnemonics = [a.mnemonic for a in actions]

    check = ctx.attr.check_elf
    has_check = "CheckElf" in mnemonics
    asserts.true(
        env,
        check == has_check,
        "expected CheckElf to be an action iff one used check_elf_file, but was " + str(has_check),
    )

    strip = not ctx.attr.no_strip
    has_strip = "CcStrip" in mnemonics
    asserts.true(
        env,
        strip == has_strip,
        "expected CcStrip to be an action unless one specified the strip_attr None (%s), but was %s" % (str(strip), str(has_strip)),
    )

    return analysistest.end(env)

cc_prebuilt_binary_test = analysistest.make(
    _cc_prebuilt_binary_test_impl,
    attrs = {
        "check_elf": attr.bool(default = True),
        "no_strip": attr.bool(default = False),
    },
)

def _cc_prebuilt_binary_simple():
    name = "_cc_prebuilt_binary_simple"
    test_name = name + "_test"

    cc_prebuilt_binary(
        name = name,
        src = "bin",
        all = True,
        tags = ["manual"],
    )
    cc_prebuilt_binary_test(
        name = test_name,
        target_under_test = name,
    )
    return test_name

def _cc_prebuilt_binary_check_elf(check):
    name = "_cc_prebuilt_binary_check_elf_" + str(check)
    test_name = name + "_test"

    cc_prebuilt_binary(
        name = name,
        src = "bin",
        check_elf_file = check,
        none = False,
        all = True,
        tags = ["manual"],
    )
    cc_prebuilt_binary_test(
        name = test_name,
        target_under_test = name,
        check_elf = check,
    )
    return test_name

def _cc_prebuilt_binary_check_elf_True():
    return _cc_prebuilt_binary_check_elf(True)

def _cc_prebuilt_binary_check_elf_False():
    return _cc_prebuilt_binary_check_elf(False)

def _cc_prebuilt_binary_no_strip(no_strip):
    name = "_cc_prebuilt_binary_no_strip_" + str(no_strip)
    test_name = name + "_test"

    cc_prebuilt_binary(
        name = name,
        src = "bin",
        none = no_strip,
        all = not no_strip,
        tags = ["manual"],
    )
    cc_prebuilt_binary_test(
        name = test_name,
        target_under_test = name,
        no_strip = no_strip,
    )
    return test_name

def _cc_prebuilt_binary_no_strip_True():
    return _cc_prebuilt_binary_no_strip(True)

def _cc_prebuilt_binary_no_strip_False():
    return _cc_prebuilt_binary_no_strip(False)

def cc_prebuilt_binary_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _cc_prebuilt_binary_simple(),
            _cc_prebuilt_binary_check_elf(True),
            _cc_prebuilt_binary_check_elf(False),
            _cc_prebuilt_binary_no_strip(True),
            _cc_prebuilt_binary_no_strip(False),
        ],
    )
