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
load(":prebuilt_binary.bzl", "prebuilt_binary")

def _prebuilt_binary_test_impl(ctx):
    env = analysistest.begin(ctx)
    tut = analysistest.target_under_test(env)
    actions = analysistest.target_actions(env)

    print("TuT:\n%s\nActions:\n%s" % (tut, str(actions)))

    asserts.true(env, True)  # TODO

    return analysistest.end(env)

prebuilt_binary_test = analysistest.make(
    _prebuilt_binary_test_impl,
    attrs = {
        "check_elf": attr.bool(default = True),
        "no_strip": attr.bool(default = False),
    },
)

def _prebuilt_binary_simple():
    name = "_prebuilt_binary_simple"
    test_name = name + "_test"

    prebuilt_binary(
        name = name,
        src = "bin",
        tags = ["manual"],
    )
    prebuilt_binary_test(
        name = test_name,
        target_under_test = name,
    )
    return test_name

def _prebuilt_binary_check_elf(check):
    name = "_prebuilt_binary_check_elf_" + str(check)
    test_name = name + "_test"

    prebuilt_binary(
        name = name,
        src = "bin",
        check_elf_file = check,
        tags = ["manual"],
    )
    prebuilt_binary_test(
        name = test_name,
        target_under_test = name,
        check_elf = check,
    )
    return test_name

def _prebuilt_binary_check_elf_True():
    return _prebuilt_binary_check_elf(True)

def _prebuilt_binary_check_elf_False():
    return _prebuilt_binary_check_elf(False)

def _prebuilt_binary_no_strip(no_strip):
    name = "_prebuilt_binary_no_strip_" + str(no_strip)
    test_name = name + "_test"

    prebuilt_binary(
        name = name,
        src = "bin",
        none = no_strip,
        tags = ["manual"],
    )
    prebuilt_binary_test(
        name = test_name,
        target_under_test = name,
        no_strip = no_strip,
    )
    return test_name

def _prebuilt_binary_no_strip_True():
    return _prebuilt_binary_no_strip(True)

def _prebuilt_binary_no_strip_False():
    return _prebuilt_binary_no_strip(False)

def prebuilt_binary_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _prebuilt_binary_simple(),
            _prebuilt_binary_check_elf(True),
            _prebuilt_binary_check_elf(False),
            _prebuilt_binary_no_strip(True),
            _prebuilt_binary_no_strip(False),
        ],
    )
