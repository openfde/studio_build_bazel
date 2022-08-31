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
load(":cc_binary_test.bzl", "strip_test_assert_flags")
load(":cc_prebuilt_binary.bzl", "cc_prebuilt_binary")

def _cc_prebuilt_binary_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)
    actions = analysistest.target_actions(env)
    mnemonics = [a.mnemonic for a in actions]
    outs = target[DefaultInfo].files.to_list()

    asserts.true(
        env,
        len(outs) == 1,
        "expected there to be 1 output; got " + str(outs),
    )

    return analysistest.end(env)

_cc_prebuilt_binary_test = analysistest.make(
    _cc_prebuilt_binary_test_impl,
    attrs = dict(
        check_elf = attr.bool(default = True),
    ),
)

def _cc_prebuilt_binary_simple():
    name = "cc_prebuilt_binary_simple"
    test_name = name + "_test"

    cc_prebuilt_binary(
        name = name,
        src = "bin",
        tags = ["manual"],
    )
    _cc_prebuilt_binary_test(
        name = test_name,
        target_under_test = name,
    )
    return test_name

def _cc_prebuilt_binary_strip_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)
    actions = analysistest.target_actions(env)
    mnemonics = [a.mnemonic for a in actions]
    has_strip = "CcStrip" in mnemonics

    if not ctx.attr.strip_flags:
        asserts.true(
            env,
            not has_strip,
            "expected to not find an action with CcStrip mnemonic in %s" % actions,
        )
        return analysistest.end(env)
    else:
        asserts.true(
            env,
            has_strip,
            "expected to find an action with CcStrip mnemonic in %s" % actions,
        )

        strip_act = [a for a in actions if a.mnemonic == "CcStrip"][0]
        strip_test_assert_flags(env, strip_act, ctx.attr.strip_flags)

    return analysistest.end(env)

_cc_prebuilt_binary_strip_test = analysistest.make(
    _cc_prebuilt_binary_strip_test_impl,
    attrs = dict(
        strip_flags = attr.string_list(),
    ),
)

def _cc_prebuilt_binary_strip_none():
    name = "cc_prebuilt_binary_strip_none"
    test_name = name + "_test"

    cc_prebuilt_binary(
        name = name,
        src = "bin",
        none = True,
        tags = ["manual"],
    )

    _cc_prebuilt_binary_strip_test(
        name = test_name,
        target_under_test = name,
        strip_flags = [],
    )

    return test_name

def _cc_prebuilt_binary_strip_keep_symbols():
    name = "cc_prebuilt_binary_strip_keep_symbols"
    test_name = name + "_test"

    cc_prebuilt_binary(
        name = name,
        src = "bin",
        keep_symbols = True,
        tags = ["manual"],
    )

    _cc_prebuilt_binary_strip_test(
        name = test_name,
        target_under_test = name,
        strip_flags = [
            "--keep-symbols",
            "--add-gnu-debuglink",
        ],
    )

    return test_name

def _cc_prebuilt_binary_strip_keep_symbols_and_debug_frame():
    name = "cc_prebuilt_binary_strip_keep_symbols_and_debug_frame"
    test_name = name + "_test"

    cc_prebuilt_binary(
        name = name,
        src = "bin",
        keep_symbols_and_debug_frame = True,
        tags = ["manual"],
    )

    _cc_prebuilt_binary_strip_test(
        name = test_name,
        target_under_test = name,
        strip_flags = [
            "--keep-symbols-and-debug-frame",
            "--add-gnu-debuglink",
        ],
    )

    return test_name

def _cc_prebuilt_binary_strip_keep_symbols_list():
    name = "cc_prebuilt_binary_strip_keep_symbols_list"
    test_name = name + "_test"

    symbols = ["foo", "bar", "baz"]
    cc_prebuilt_binary(
        name = name,
        src = "bin",
        keep_symbols_list = symbols,
        tags = ["manual"],
    )

    _cc_prebuilt_binary_strip_test(
        name = test_name,
        target_under_test = name,
        strip_flags = [
            "-k" + ",".join(symbols),
            "--add-gnu-debuglink",
        ],
    )

    return test_name

def _cc_prebuilt_binary_strip_all():
    name = "cc_prebuilt_binary_strip_all"
    test_name = name + "_test"

    cc_prebuilt_binary(
        name = name,
        src = "bin",
        all = True,
        tags = ["manual"],
    )

    _cc_prebuilt_binary_strip_test(
        name = test_name,
        target_under_test = name,
        strip_flags = [
            "--add-gnu-debuglink",
        ],
    )

    return test_name

def cc_prebuilt_binary_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _cc_prebuilt_binary_simple(),
            _cc_prebuilt_binary_strip_none(),
            _cc_prebuilt_binary_strip_keep_symbols(),
            _cc_prebuilt_binary_strip_keep_symbols_and_debug_frame(),
            _cc_prebuilt_binary_strip_keep_symbols_list(),
            _cc_prebuilt_binary_strip_all(),
        ],
    )
