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
load(":stripped_cc_common.bzl", "common_strip_attrs", "needs_strip")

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

    strip = not ctx.attr.no_strip  #needs_strip(ctx.attr)
    has_strip = "CcStrip" in mnemonics
    asserts.true(
        env,
        strip == has_strip,
        "expected CcStrip to be an action given specified the strip_attrs:\n\t%s\n, but the only actions were:\n\t%s" % (str(ctx.attr), str(mnemonics)),
    )

    return analysistest.end(env)

_cc_prebuilt_binary_test = analysistest.make(
    _cc_prebuilt_binary_test_impl,
    attrs = dict(
        common_strip_attrs,
        check_elf = attr.bool(default = True),
        no_strip = attr.bool(default = False),
    ),
)

def _cc_prebuilt_binary_simple():
    name = "cc_prebuilt_binary_simple"
    test_name = name + "_test"

    cc_prebuilt_binary(
        name = name,
        src = "bin",
        all = True,
        tags = ["manual"],
    )
    _cc_prebuilt_binary_test(
        name = test_name,
        target_under_test = name,
    )
    return test_name

def _cc_prebuilt_binary_check_elf(check):
    name = "cc_prebuilt_binary_check_elf_" + str(check)
    test_name = name + "_test"

    cc_prebuilt_binary(
        name = name,
        src = "bin",
        check_elf_file = check,
        none = False,
        all = True,
        tags = ["manual"],
    )
    _cc_prebuilt_binary_test(
        name = test_name,
        target_under_test = name,
        check_elf = check,
    )
    return test_name

def _cc_prebuilt_binary_no_strip(no_strip):
    name = "cc_prebuilt_binary_no_strip_" + str(no_strip)
    test_name = name + "_test"

    cc_prebuilt_binary(
        name = name,
        src = "bin",
        none = no_strip,
        all = not no_strip,
        tags = ["manual"],
    )
    _cc_prebuilt_binary_test(
        name = test_name,
        target_under_test = name,
        no_strip = no_strip,
    )
    return test_name

def _cc_prebuilt_binary_validation_test_impl(ctx):
    env = analysistest.begin(ctx)
    actions = analysistest.target_actions(env)
    target = analysistest.target_under_test(env)

    # Make sure we've a _validation
    if OutputGroupInfo not in target:
        analysistest.fail(env, "OutputGroupInfo contained no _validation:\n%s", str(outs))
    outs = target[OutputGroupInfo]._validation.to_list()

    # Fail if any action's input is using the fake validation output
    for act in actions:
        for out in outs:
            if out in act.inputs.to_list():
                analysistest.fail(
                    env,
                    "%s is a (fake) validation action output, but is an input to action %s" % (
                        out,
                        act,
                    ),
                )

    return analysistest.end(env)

_cc_prebuilt_binary_validation_test = analysistest.make(_cc_prebuilt_binary_validation_test_impl)

def _cc_prebuilt_binary_validation_is_valid_test():
    name = "cc_prebuilt_binary_validation_is_valid"
    test_name = name + "_test"

    cc_prebuilt_binary(
        name = name,
        src = "bin",
        all = True,
        tags = ["manual"],
    )
    _cc_prebuilt_binary_validation_test(
        name = test_name,
        target_under_test = name,
    )
    return test_name

def cc_prebuilt_binary_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _cc_prebuilt_binary_simple(),
            _cc_prebuilt_binary_check_elf(True),
            _cc_prebuilt_binary_check_elf(False),
            _cc_prebuilt_binary_no_strip(True),
            _cc_prebuilt_binary_no_strip(False),
            _cc_prebuilt_binary_validation_is_valid_test(),
        ],
    )
