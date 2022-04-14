load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load(":flex.bzl", "genlex")

FLEX_PATH = "bazel-out/host/bin/prebuilts/build-tools/flex"
ROOT_PATH = "build/bazel/rules/cc/"
OUT_PATH = "bin/build/bazel/rules/cc/"

def assertArgs(env, actual, basename, c_ext, l_ext, test_name):
    asserts.equals(
        env,
        FLEX_PATH,
        actual[0],
        "Flex command was incorrect for target %s. Expected %s but got %s" % (
            basename,
            FLEX_PATH,
            actual[0],
        ),
    )

    found_out = False
    found_prefix = False
    for i in range(len(actual))[1:-2]:
        if actual[i] == "-o":
            found_out = True

            # Path will vary based on lunch target. Check ending and beginning
            # instead of checking for presence in the list
            asserts.true(
                env,
                actual[i + 1].startswith("bazel-out"),
                "output for target %s not in bazel-out dir for test %s" % (
                    basename,
                    test_name,
                ),
            )
            expected_path = "%s%s.%s" % (OUT_PATH, basename, c_ext)
            asserts.true(
                env,
                actual[i + 1].endswith(expected_path),
                "Expected path %s but got %s for target %s in test %s" % (
                    expected_path,
                    actual[i + 1],
                    basename,
                    test_name,
                ),
            )
        if actual[i] == "-P":
            found_prefix = True
            asserts.equals(
                env,
                basename,
                actual[i + 1],
                "Expected prefix %s but got %s for target %s in test %s" % (
                    basename,
                    actual[i + 1],
                    basename,
                    test_name,
                ),
            )
    asserts.true(
        env,
        found_out,
        "output not found for target %s in test %s" % (basename, test_name),
    )
    asserts.true(
        env,
        found_prefix,
        "prefix not found for target %s in test %s" % (
            basename,
            test_name,
        ),
    )

    expected_input = "%s%s.%s" % (ROOT_PATH, basename, l_ext)
    asserts.equals(
        env,
        expected_input,
        actual[-1],
        "Expected Input argument %s but got %s for target %s in test %s" % (
            expected_input,
            actual[-1],
            basename,
            test_name,
        ),
    )

def assert_input(env, actual_list, expected_item, target_name, test_name):
    asserts.true(
        env,
        expected_item in actual_list,
        ("Input file %s not present or incorrect in Bazel action for " +
         "target %s in test %s") % (
            expected_item,
            target_name,
            test_name,
        ),
    )

# Path will vary based on lunch target. Check ending and beginning instead of
# checking for presence in the list
def assert_output(env, actual_list, expected_item, target_name, test_name):
    for actual_item in actual_list:
        if (actual_item.endswith(expected_item) and
            actual_item.startswith("bazel-out")):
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
    assertArgs(env, actions[0].argv, "foo", "c", "l", "l_files_test")
    assertArgs(env, actions[1].argv, "bar", "c", "lex", "l_files_test")

    assert_input(
        env,
        [input.path for input in actions[0].inputs.to_list()],
        "%s%s" % (ROOT_PATH, "foo.l"),
        "foo",
        "l_files_test",
    )
    assert_input(
        env,
        [input.path for input in actions[1].inputs.to_list()],
        "%s%s" % (ROOT_PATH, "bar.lex"),
        "bar",
        "l_files_test",
    )

    assert_output(
        env,
        [output.path for output in actions[0].outputs.to_list()],
        "%s%s" % (OUT_PATH, "foo.c"),
        "foo",
        "l_files_test",
    )
    assert_output(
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
        srcs = ["foo.l", "bar.lex"],
        tags = ["manual"],
    )
    l_files_test(name = "l_files_test", target_under_test = ":l_files_subject")

def _ll_files_test_impl(ctx):
    env = analysistest.begin(ctx)

    actions = analysistest.target_actions(env)

    asserts.equals(env, 2, len(actions))
    assertArgs(env, actions[0].argv, "foo", "cc", "ll", "ll_files_tst_impl")
    assertArgs(env, actions[1].argv, "bar", "cc", "lpp", "ll_files_tst_impl")

    string_inputs_foo = [input.path for input in actions[0].inputs.to_list()]
    assert_input(
        env,
        string_inputs_foo,
        "%s%s" % (ROOT_PATH, "foo.ll"),
        "foo",
        "ll_files_test",
    )
    string_inputs_bar = [input.path for input in actions[1].inputs.to_list()]
    assert_input(
        env,
        string_inputs_bar,
        "%s%s" % (ROOT_PATH, "bar.lpp"),
        "bar",
        "ll_files_test",
    )
    assert_output(
        env,
        [output.path for output in actions[0].outputs.to_list()],
        "%s%s" % (OUT_PATH, "foo.cc"),
        "foo",
        "ll_files_test",
    )
    assert_output(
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
        srcs = ["foo.ll", "bar.lpp"],
        tags = ["manual"],
    )
    ll_files_test(
        name = "ll_files_test",
        target_under_test = ":ll_files_subject",
    )

def _prefix_test_impl(ctx):
    env = analysistest.begin(ctx)
    actions = analysistest.target_actions(env)

    found_prefix = False
    actual = actions[0].argv
    for i in range(len(actual))[1:-2]:
        if actual[i] == "-P":
            found_prefix = True
            asserts.equals(
                env,
                "prefix",
                actual[i + 1],
                "Expected prefix %s but got %s" % ("prefix", actual[i + 1]),
            )
            break
    asserts.true(
        env,
        found_prefix,
        "No prefix found for test test_prefix",
    )

    return analysistest.end(env)

prefix_test = analysistest.make(_prefix_test_impl)

def _test_prefix():
    genlex(
        name = "prefix_subject",
        srcs = ["with_prefix.l"],
        prefix = "prefix",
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
        srcs = ["foo_lexopts.l"],
        lexopts = ["foo_opt", "bar_opt"],
        tags = ["manual"],
    )

    lexopts_test(
        name = "lexopts_test",
        target_under_test = ":lexopts_subject",
    )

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
        srcs = ["foo.l", "bar.ll"],
        tags = ["manual"],
    )
    l_and_ll_files_fails_test(
        name = "l_and_ll_files_fails_test",
        target_under_test = ":l_and_ll_files_fails_subject",
    )

def flex_test_suite(name):
    _test_l_files()
    _test_ll_files()
    _test_prefix()
    _test_lexopts()
    _test_l_and_ll_files_fails()

    native.test_suite(
        name = name,
        tests = [
            ":l_files_test",
            ":ll_files_test",
            ":prefix_test",
            ":lexopts_test",
            ":l_and_ll_files_fails_test",
        ],
    )
