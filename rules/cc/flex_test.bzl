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
load(":flex.bzl", "genlex")

ROOT_PATH = "build/bazel/rules/cc/"
OUT_PATH = "bin/build/bazel/rules/cc/"

def _assert_arg(
        env,
        actual_list,
        helper_func,
        expected_name,
        expected_value,
        target_name):
    found_arg = False
    for i in range(len(actual_list))[1:]:
        found_arg = helper_func(
            env,
            actual_list,
            i,
            expected_name,
            expected_value,
        )
        if found_arg == True:
            return
    asserts.true(
        env,
        found_arg,
        ("%s argument not found in command for target %s. Actual list: " +
         "%s") % (
            expected_name,
            target_name,
            actual_list,
        ),
    )

# Path will vary based on lunch target. Check ending instead of checking for
# presence in the list
def _assert_output(env, actual_list, expected_item, target_name, test_name):
    for actual_item in actual_list:
        if actual_item.endswith(expected_item):
            return
    asserts.true(
        env,
        False,
        ("Expected output %s not present or incorrect in Bazel action for " +
         "target %s in test %s") % (expected_item, target_name, test_name),
    )

def _l_files_test_impl(ctx):
    env = analysistest.begin(ctx)

    actions = analysistest.target_actions(env)

    asserts.equals(env, 2, len(actions))

    actual_list_foo = [input.path for input in actions[0].inputs.to_list()]
    expected_path_foo = "%s%s" % (ROOT_PATH, "foo.l")
    asserts.true(
        env,
        expected_path_foo in actual_list_foo,
        ("Input file %s not present or incorrect in Bazel action for " +
         "target foo. Actual list of inputs: %s") % (
            expected_path_foo,
            actual_list_foo,
        ),
    )
    actual_list_bar = [input.path for input in actions[1].inputs.to_list()]
    expected_path_bar = "%s%s" % (ROOT_PATH, "bar.l")
    asserts.true(
        env,
        expected_path_bar in actual_list_bar,
        ("Input file %s not present or incorrect in Bazel action for " +
         "target bar. Actual list of inputs: %s") % (
            expected_path_bar,
            actual_list_bar,
        ),
    )

    _assert_output(
        env,
        [output.path for output in actions[0].outputs.to_list()],
        "%s%s" % (OUT_PATH, "foo.c"),
        "foo",
        "l_files_test",
    )
    _assert_output(
        env,
        [output.path for output in actions[1].outputs.to_list()],
        "%s%s" % (OUT_PATH, "bar.c"),
        "bar",
        "l_files_test",
    )

    return analysistest.end(env)

l_files_test = analysistest.make(_l_files_test_impl)

def _test_l_files():
    genlex(
        name = "l_files_subject",
        srcs = ["foo.l", "bar.l"],
        tags = ["manual"],
    )
    l_files_test(name = "l_files_test", target_under_test = ":l_files_subject")

def _ll_files_test_impl(ctx):
    env = analysistest.begin(ctx)

    actions = analysistest.target_actions(env)

    asserts.equals(env, 2, len(actions))

    actual_list_foo = [input.path for input in actions[0].inputs.to_list()]
    expected_path_foo = "%s%s" % (ROOT_PATH, "foo.ll")
    asserts.true(
        env,
        expected_path_foo in actual_list_foo,
        ("Input file %s not present or incorrect in Bazel action for " +
         "target foo. Actual list of inputs: %s") % (
            expected_path_foo,
            actual_list_foo,
        ),
    )
    actual_list_bar = [input.path for input in actions[1].inputs.to_list()]
    expected_path_bar = "%s%s" % (ROOT_PATH, "bar.ll")
    asserts.true(
        env,
        expected_path_bar in actual_list_bar,
        ("Input file %s not present or incorrect in Bazel action for " +
         "target bar. Actual list of inputs: %s") % (
            expected_path_bar,
            actual_list_bar,
        ),
    )

    _assert_output(
        env,
        [output.path for output in actions[0].outputs.to_list()],
        "%s%s" % (OUT_PATH, "foo.cc"),
        "foo",
        "ll_files_test",
    )
    _assert_output(
        env,
        [output.path for output in actions[1].outputs.to_list()],
        "%s%s" % (OUT_PATH, "bar.cc"),
        "bar",
        "ll_files_test",
    )

    return analysistest.end(env)

ll_files_test = analysistest.make(_ll_files_test_impl)

def _test_ll_files():
    genlex(
        name = "ll_files_subject",
        srcs = ["foo.ll", "bar.ll"],
        tags = ["manual"],
    )
    ll_files_test(
        name = "ll_files_test",
        target_under_test = ":ll_files_subject",
    )

def _assert_output_arg_helper(
        env,
        actual_list,
        i,
        expected_name,
        expected_value):
    if actual_list[i] == expected_name:
        asserts.true(
            env,
            actual_list[i + 1].endswith(expected_value),
            "Expected value %s for arg %s but got %s for target foo" % (
                expected_value,
                expected_name,
                actual_list[i + 1],
            ),
        )
        return True
    return False

def _output_arg_test_impl(ctx):
    env = analysistest.begin(ctx)

    actions = analysistest.target_actions(env)
    actual_list = actions[0].argv
    expected_value = "%s%s" % (ROOT_PATH, "foo.c")

    _assert_arg(
        env,
        actual_list,
        _assert_output_arg_helper,
        "-o",
        expected_value,
        "foo",
    )
    _assert_output(env, actual_list, expected_value, "foo", "-o")

    return analysistest.end(env)

output_arg_test = analysistest.make(_output_arg_test_impl)

def _test_output_arg():
    genlex(
        name = "output_arg_subject",
        srcs = ["foo.l"],
        tags = ["manual"],
    )
    output_arg_test(
        name = "output_arg_test",
        target_under_test = ":output_arg_subject",
    )

def _assert_input_arg_helper(
        ctx,
        actual_list,
        i,
        expected_name,
        expected_value):
    if actual_list[i] == expected_value:
        return True
    return False

def _input_arg_test_impl(ctx):
    env = analysistest.begin(ctx)

    actions = analysistest.target_actions(env)
    actual_list = actions[0].argv
    expected_value = "%s%s" % (ROOT_PATH, "foo.l")

    _assert_arg(
        env,
        actual_list,
        _assert_input_arg_helper,
        "input",
        expected_value,
        "foo",
    )
    asserts.true(
        env,
        expected_value in [input.path for input in actions[0].inputs.to_list()],
        "Input file %s not present or incorrect in Bazel action" %
        expected_value,
    )
    return analysistest.end(env)

input_arg_test = analysistest.make(_input_arg_test_impl)

def _test_input_arg():
    genlex(
        name = "input_arg_subject",
        srcs = ["foo.l"],
        tags = ["manual"],
    )
    input_arg_test(
        name = "input_arg_test",
        target_under_test = ":input_arg_subject",
    )

def _assert_prefix_arg_helper(
        env,
        actual_list,
        i,
        expected_name,
        expected_value):
    if actual_list[i] == expected_name:
        asserts.equals(
            env,
            expected_value,
            actual_list[i + 1],
            "Expected value %s for arg %s but got %s for target foo" % (
                expected_value,
                expected_name,
                actual_list[i + 1],
            ),
        )
        return True
    return False

def _prefix_test_impl(ctx):
    env = analysistest.begin(ctx)

    actions = analysistest.target_actions(env)

    _assert_arg(
        env,
        actions[0].argv,
        _assert_prefix_arg_helper,
        "-P",
        "foo",
        "prefix_test",
    )

    return analysistest.end(env)

prefix_test = analysistest.make(_prefix_test_impl)

def _test_prefix():
    genlex(
        name = "prefix_subject",
        srcs = ["foo.ll"],
        tags = ["manual"],
    )
    prefix_test(
        name = "prefix_test",
        target_under_test = ":prefix_subject",
    )

def _lexopts_test_impl(ctx):
    env = analysistest.begin(ctx)
    actions = analysistest.target_actions(env)

    actual_args = actions[0].argv
    asserts.true(
        env,
        "foo_opt" in actual_args,
        ("Did not find expected lexopt foo_opt %s for target foo in test " +
         "lexopts_test") % actual_args,
    )
    asserts.true(
        env,
        "bar_opt" in actual_args,
        ("Did not find expected lexopt bar_opt %s for target bars in test " +
         "lexopts_test") % actual_args,
    )

    return analysistest.end(env)

lexopts_test = analysistest.make(_lexopts_test_impl)

def _test_lexopts():
    genlex(
        name = "lexopts_subject",
        srcs = ["foo_lexopts.ll"],
        lexopts = ["foo_opt", "bar_opt"],
        tags = ["manual"],
    )

    lexopts_test(
        name = "lexopts_test",
        target_under_test = ":lexopts_subject",
    )

# TODO(b/190006308): When fixed, l and ll sources can coexist. Remove this test
def _l_and_ll_files_fails_test_impl(ctx):
    env = analysistest.begin(ctx)

    asserts.expect_failure(
        env,
        "srcs contains both .l and .ll files. Please use separate targets.",
    )

    return analysistest.end(env)

l_and_ll_files_fails_test = analysistest.make(
    _l_and_ll_files_fails_test_impl,
    expect_failure = True,
)

def _test_l_and_ll_files_fails():
    genlex(
        name = "l_and_ll_files_fails_subject",
        srcs = ["foo_fails.l", "bar_fails.ll"],
        tags = ["manual"],
    )
    l_and_ll_files_fails_test(
        name = "l_and_ll_files_fails_test",
        target_under_test = ":l_and_ll_files_fails_subject",
    )

def flex_test_suite(name):
    _test_l_files()
    _test_ll_files()
    _test_output_arg()
    _test_input_arg()
    _test_prefix()
    _test_lexopts()
    _test_l_and_ll_files_fails()

    native.test_suite(
        name = name,
        tests = [
            ":l_files_test",
            ":ll_files_test",
            ":output_arg_test",
            ":input_arg_test",
            ":prefix_test",
            ":lexopts_test",
            ":l_and_ll_files_fails_test",
        ],
    )
