"""
Copyright (C) 2022 The Android Open Source Project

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
load(":bpf.bzl", "bpf")

def _basic_bpf_test_impl(ctx):
    env = analysistest.begin(ctx)
    actions = analysistest.target_actions(env)

    asserts.equals(
        env,
        expected = ctx.attr.action_count,
        actual = len(actions),
    )

    if len(env.failures) == 0:
        if ctx.attr.action_count == 2:
            # test 'unstripped' is correctly added
            asserts.true(
                env,
                "unstripped" in actions[0].argv[-1],
                "'unstripped' is not in the output path of clang command output",
            )
            asserts.true(
                env,
                "unstripped" in actions[1].argv[-3],
                "'unstripped' is not in the input path of strip command output",
            )
        asserts.true(
            env,
            "unstripped" not in actions[-1].argv[-1],
            "'unstripped' is in the output path of clang command output",
        )

        if len(ctx.attr.expected_flags) > 0:
            for flag in ctx.attr.expected_flags:
                asserts.true(
                    env,
                    flag in actions[0].argv,
                    "Expected flag (%s) is not in actual flags" % (flag),
                )
        if len(ctx.attr.unexpected_flags) > 0:
            for flag in ctx.attr.unexpected_flags:
                asserts.true(
                    env,
                    flag not in actions[0].argv,
                    "Unexpected flag (%s) is in actual flags" % (flag),
                )

        if len(ctx.attr.includes) > 0:
            for dir in ctx.attr.includes:
                index = actions[0].argv.index(dir)
                asserts.true(
                    env,
                    actions[0].argv[index - 1] == "-I",
                    "Directory %s is not after '-I' tag in clang command" % (dir),
                )

    return analysistest.end(env)

basic_bpf_test = analysistest.make(
    _basic_bpf_test_impl,
    attrs = {
        "expected_flags": attr.string_list(),
        "unexpected_flags": attr.string_list(),
        "action_count": attr.int(),
        "includes": attr.string_list(),
    },
)

def test_all_attrs_bpf_true():
    name = "test_all_attrs_bpf_true"
    cflags = ["cflag1", "cflag2"]
    include_dirs = ["foo/bar1", "foo/bar2"]
    bpf(
        name = name + "_target",
        srcs = [name + "_src.c"],
        cflags = cflags,
        include_dirs = include_dirs,
        btf = True,
        tags = ["manual"],
    )
    basic_bpf_test(
        name = name,
        target_under_test = name + "_target",
        expected_flags = ["-g"] + cflags,
        action_count = 2,
        includes = include_dirs,
    )
    return name

def test_bpf_false():
    name = "test_bpf_false"
    bpf(
        name = name + "_target",
        srcs = [name + "_src.c"],
        cflags = ["cflags1", "cflags2"],
        include_dirs = ["foo/bar1", "foo/bar2"],
        btf = False,
        tags = ["manual"],
    )
    basic_bpf_test(
        name = name,
        target_under_test = name + "_target",
        unexpected_flags = ["-g"],
        action_count = 1,
    )
    return name

def bpf_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            test_all_attrs_bpf_true(),
            test_bpf_false(),
        ],
    )
