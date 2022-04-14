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
            asserts.equals(env, "%s.%s" % (basename, c_ext), actual[i + 1])
        if actual[i] == "-P":
            found_prefix = True
            asserts.equals(env, basename, actual[i + 1])
    asserts.true(env, found_out)
    asserts.true(env, found_prefix)

    asserts.equals(env, "%s%s.%s" % (ROOT_PATH, basename, l_ext), actual[-1])

# Happy paths
def _l_files_test_impl(ctx):
    env = analysistest.begin(ctx)

    target_under_test = analysistest.target_under_test(env)
    actions = analysistest.target_actions(env)

    asserts.equals(env, 2, len(actions))
    assertArgs(env, actions[0].argv, "foo", "c", "l")
    assertArgs(env, actions[1].argv, "bar", "c", "l")

    string_inputs_foo = [input.path for input in actions[0].inputs.to_list()]
    asserts.true(env, "%s%s" % (ROOT_PATH, "foo.l") in string_inputs_foo)
    string_inputs_bar = [input.path for input in actions[1].inputs.to_list()]
    asserts.true(env, "%s%s" % (ROOT_PATH, "bar.l") in string_inputs_bar)

    string_outputs_foo = [output.path for output in actions[0].outputs.to_list()]
    asserts.true(env, "%s%s" % (OUT_PATH, "foo.c") in string_outputs_foo)
    string_outputs_bar = [output.path for output in actions[1].outputs.to_list()]
    asserts.true(env, "%s%s" % (OUT_PATH, "bar.c") in string_outputs_bar)

    return analysistest.end(env)

l_file_test = analysistest.make(_l_files_test_impl)

def _test_l_files():
    #    native.sh_binary(name = "l_files_subject", srcs = ["foo.sh"])
    genlex(
        name = "l_files_subject",
        srcs = ["foo.l", "bar.l"],
        tags = ["manual"],
    )
    l_file_test(name = "l_files_test", target_under_test = ":l_files_subject")

#def _ll_files_test_impl(ctx):
#    pass
#
#ll_files_test = analysistest.make(_ll_files_test_impl)
#
#def _test_ll_files():
#    pass
#
#def _l_and_ll_files_test_impl(ctx):
#    env = analysistest.begin(ctx)
#    pass
#
#l_and_ll_files_test = analysistest.make(_l_and_ll_files_test_impl)
#
#def _test_l_and_ll_files():
#    pass
#
#def _header_file_test_impl(ctx):
#    pass
#
#header_file_test = analysistest.make(_header_file_test_impl)
#
#def _test_header_file():
#    pass
#
## Sad paths
#def _fails_on_invalid_ext_test_impl(ctx):
#    pass
#
#fails_on_invalid_ext_test = analysistest.make(_fails_on_invalid_ext_test_impl)
#
#def _test_fails_on_invalid_ext():
#    pass

def flex_test_suite(name):
    _test_l_files()
    native.test_suite(
        name = name,
        tests = [
            ":l_files_test",
            # TODO tests
        ],
    )
