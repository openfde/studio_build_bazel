load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load(":flex.bzl", "genlex")

FLEX_PATH = "bazel-out/host/bin/prebuilts/build-tools/flex"
ROOT_PATH = "build/bazel/rules/cc/"
OUT_PATH = "bazel-out/android_target-fastbuild/bin/build/bazel/rules/cc/"

def assertArgs(env, actual, basename, c_ext, l_ext):
    asserts.equals(env, FLEX_PATH, actual[0])

    found_out = False
    found_prefix = False
    for i in range(len(actual))[1:-2]:
        if actual[i] == "-o":
            found_out = True
            asserts.equals(env,
                           "%s%s.%s" % (OUT_PATH, basename, c_ext),
                           actual[i + 1])
        if actual[i] == "-P":
            found_prefix = True
            asserts.equals(env, basename, actual[i + 1])
    asserts.true(env, found_out)
    asserts.true(env, found_prefix)

    asserts.equals(env, "%s%s.%s" % (ROOT_PATH, basename, l_ext), actual[-1])

def _l_files_test_impl(ctx):
    env = analysistest.begin(ctx)

    actions = analysistest.target_actions(env)

    asserts.equals(env, 2, len(actions))
    assertArgs(env, actions[0].argv, "foo", "c", "l")
    assertArgs(env, actions[1].argv, "bar", "c", "lex")

    string_inputs_foo = [input.path for input in actions[0].inputs.to_list()]
    asserts.true(env, "%s%s" % (ROOT_PATH, "foo.l") in string_inputs_foo)
    string_inputs_bar = [input.path for input in actions[1].inputs.to_list()]
    asserts.true(env, "%s%s" % (ROOT_PATH, "bar.lex") in string_inputs_bar)

    string_outputs_foo = [
        output.path
        for output in actions[0].outputs.to_list()
    ]
    asserts.true(env, "%s%s" % (OUT_PATH, "foo.c") in string_outputs_foo)
    string_outputs_bar = [
        output.path
        for output in actions[1].outputs.to_list()
    ]
    asserts.true(env, "%s%s" % (OUT_PATH, "bar.c") in string_outputs_bar)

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
    assertArgs(env, actions[0].argv, "foo", "cc", "ll")
    assertArgs(env, actions[1].argv, "bar", "cc", "lpp")

    string_inputs_foo = [input.path for input in actions[0].inputs.to_list()]
    asserts.true(env, "%s%s" % (ROOT_PATH, "foo.ll") in string_inputs_foo)
    string_inputs_bar = [input.path for input in actions[1].inputs.to_list()]
    asserts.true(env, "%s%s" % (ROOT_PATH, "bar.lpp") in string_inputs_bar)

    string_outputs_foo = [
        output.path
        for output in actions[0].outputs.to_list()
    ]
    asserts.true(env, "%s%s" % (OUT_PATH, "foo.cc") in string_outputs_foo)
    string_outputs_bar = [
        output.path
        for output in actions[1].outputs.to_list()
    ]
    asserts.true(env, "%s%s" % (OUT_PATH, "bar.cc") in string_outputs_bar)

    return analysistest.end(env)

ll_files_test = analysistest.make(_ll_files_test_impl)

def _test_ll_files():
    genlex(
        name = "ll_files_subject",
        srcs = ["foo.ll", "bar.lpp"],
        tags = ["manaul"],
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
            asserts.equals(env, "prefix", actual[i + 1])
            break
    asserts.true(env, found_prefix)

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

    asserts.true(env, "foo_opt" in actions[0].argv)
    asserts.true(env, "bar_opt" in actions[0].argv)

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
