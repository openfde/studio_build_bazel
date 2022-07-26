load("//build/bazel/rules:sysprop_library.bzl", "sysprop_library")
load(":cc_sysprop_library.bzl", "cc_sysprop_library")
load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

ROOT_PATH = "build/bazel/rules/cc"

def _assert_outputs(env, actual_outputs, name):
    actual_output_strings = [
        file.short_path
        for file in actual_outputs
    ]
    asserts.true(
        env,
        "%s/sysprop/%s/path/to/%s/%s.sysprop.cpp" % (
            ROOT_PATH,
            ROOT_PATH,
            name,
            name,
        ) in actual_output_strings,
        ("Generated cpp source file for %s.sysprop not present in " +
         "output.\n" +
         "Actual output: %s") % (name, actual_output_strings),
    )
    asserts.true(
        env,
        "%s/sysprop/include/%s/path/to/%s/%s.sysprop.h" % (
            ROOT_PATH,
            ROOT_PATH,
            name,
            name,
        ) in actual_output_strings,
        ("Generated header source file for %s.sysprop not present in " +
         "output.\n" +
         "Actual output: %s") % (name, actual_output_strings),
    )
    asserts.true(
        env,
        "%s/sysprop/public/include/%s/path/to/%s/%s.sysprop.h" % (
            ROOT_PATH,
            ROOT_PATH,
            name,
            name,
        ) in actual_output_strings,
        ("Generated public header source file for %s.sysprop not present " +
         "in output.\n" +
         "Actual output: %s") % (name, actual_output_strings),
    )

def _provides_correct_outputs_test_impl(ctx):
    env = analysistest.begin(ctx)

    target_under_test = analysistest.target_under_test(env)
    output_files = target_under_test[DefaultInfo].files.to_list()

    asserts.true(env, len(output_files) == 3)
    _assert_outputs(env, output_files, "foo")

    return analysistest.end(env)

provides_correct_outputs_test = analysistest.make(
    _provides_correct_outputs_test_impl,
)

def _provides_correct_outputs_multi_file_test_impl(ctx):
    env = analysistest.begin(ctx)

    target_under_test = analysistest.target_under_test(env)
    output_files = target_under_test[DefaultInfo].files.to_list()

    asserts.true(env, len(output_files) == 6)
    for name in ["foo", "bar"]:
        _assert_outputs(env, output_files, name)

    return analysistest.end(env)

provides_correct_outputs_multi_file_test = analysistest.make(
    _provides_correct_outputs_multi_file_test_impl,
)

def _assert_includes(env, ctx, actual_includes):
    expected_package_relative_include = "%s/sysprop/include" % (
        ROOT_PATH,
    )
    asserts.true(
        env,
        expected_package_relative_include in actual_includes,
        ("Package relative include incorrect or not found in CcInfo.\n" +
         "Expected value: %s\n" +
         "Actual output: %s") % (
            expected_package_relative_include,
            actual_includes,
        ),
    )
    expected_root_relative_include = "%s/%s" % (
        ctx.var["GENDIR"],
        expected_package_relative_include,
    )
    asserts.true(
        env,
        expected_root_relative_include in actual_includes,
        ("Root relative include incorrect or not found in CcInfo.\n" +
         "Expected value: %s\n" +
         "Actual output: %s") % (
            expected_root_relative_include,
            actual_includes,
        ),
    )
    asserts.true(
        env,
        len(actual_includes) == 2,
        ("CcInfo includes should contain a package relative and a " +
         "root-relative path and nothing else. Actual output: %s" % (
             actual_includes,
         )),
    )

def _assert_ccinfo_headers(env, actual_headers, names):
    actual_header_strings = [
        header.short_path
        for header in actual_headers
    ]
    for name in names:
        asserts.true(
            "%ssysprop/include/%spath/to/%s/%s.sysprop.h" % (
                ROOT_PATH,
                ROOT_PATH,
                name,
                name,
            ) in actual_header_strings,
            ("Generated header file for %s.sysprop not present in CcInfo " +
             "headers. Actual output: %s") % (name, actual_header_strings),
        )
    asserts.true(
        env,
        len(actual_headers) == len(names),
        ("List of generated headers in CcInfo was incorrect length. Actual " +
         "output: %s" % actual_headers),
    )

# TODO(b/240466571): The following two tests will be notably different after
#                    implementing exported include selection
def _provides_correct_ccinfo_test_impl(ctx):
    env = analysistest.begin(ctx)

    target_under_test = analysistest.target_under_test(env)
    target_ccinfo = target_under_test[CcInfo]

    _assert_includes(
        env,
        ctx,
        target_ccinfo.compilation_context.includes.to_list(),
    )
    _assert_ccinfo_headers(
        env,
        target_ccinfo.compilation_context.headers.to_list(),
        ["foo"],
    )

    return analysistest.end(env)

provides_correct_ccinfo_test = analysistest.make(
    _provides_correct_ccinfo_test_impl,
)

def _provides_correct_ccinfo_multi_file_test_impl(ctx):
    env = analysistest.begin(ctx)

    target_under_test = analysistest.target_under_test(env)
    target_ccinfo = target_under_test[CcInfo]

    _assert_includes(
        env,
        ctx,
        target_ccinfo.compilation_context.includes.to_list(),
    )
    _assert_ccinfo_headers(
        env,
        target_ccinfo.compilation_context.headers.to_list(),
        ["foo", "bar"],
    )

    return analysistest.end(env)

provides_correct_ccinfo_multi_file_test = analysistest.make(
    _provides_correct_ccinfo_multi_file_test_impl,
)

def _get_arg_error_msg(arg_name, expected_value, cli_string):
    return ("Argument %s was not found or had unexpected value.\n" +
            "Expected value: %s\n" +
            "Command: %s") % (arg_name, expected_value, cli_string)

def _assert_arg_matches_path(env, ctx, cli_string, arg_name, expected_path):
    asserts.true(
        env,
        "%s %s/%s/%s" % (
            arg_name,
            ctx.var["GENDIR"],
            ROOT_PATH,
            expected_path,
        ) in cli_string,
        _get_arg_error_msg(arg_name, expected_path, cli_string),
    )

def _validate_args(env, ctx, arg_list, name):
    cli_string = " ".join(arg_list)
    _assert_arg_matches_path(
        env,
        ctx,
        cli_string,
        "--header-dir",
        "sysprop/include/%s" % ROOT_PATH,
    )
    _assert_arg_matches_path(
        env,
        ctx,
        cli_string,
        "--public-header-dir",
        "sysprop/public/include/%s" % ROOT_PATH,
    )
    _assert_arg_matches_path(
        env,
        ctx,
        cli_string,
        "--source-dir",
        "sysprop/%s" % ROOT_PATH,
    )
    expected_include_name = "%s.sysprop.h" % name
    asserts.true(
        env,
        ("--include-name %s" % expected_include_name) in cli_string,
        _get_arg_error_msg("--include-name", expected_include_name, cli_string),
    )
    expected_input = "%s/path/to/%s/%s.sysprop" % (ROOT_PATH, name, name)
    asserts.true(
        env,
        expected_input in cli_string,
        ("Input argument not found.\n" +
         "Expected Value: %s\n" +
         "Command: %s") % (expected_input, cli_string),
    )

def _correct_args_test_impl(ctx):
    env = analysistest.begin(ctx)

    actions = analysistest.target_actions(env)

    asserts.equals(env, 1, len(actions))
    _validate_args(env, ctx, actions[0].argv, "foo")

    return analysistest.end(env)

correct_args_test = analysistest.make(_correct_args_test_impl)

def _correct_args_multi_file_test_impl(ctx):
    env = analysistest.begin(ctx)

    actions = analysistest.target_actions(env)

    asserts.equals(env, 2, len(actions))
    _validate_args(env, ctx, actions[0].argv, "foo")
    _validate_args(env, ctx, actions[1].argv, "bar")

    return analysistest.end(env)

correct_args_multi_file_test = analysistest.make(
    _correct_args_multi_file_test_impl,
)

def _create_test_targets(name, rule_func, multi = False):
    final_name = name
    srcs = ["path/to/foo/foo.sysprop"]
    if multi:
        final_name = name + "_multi_file"
        srcs += ["path/to/bar/bar.sysprop"]
    wrapper_name = final_name + "_wrapper"
    test_name = final_name + "_test"
    sysprop_library(
        name = wrapper_name,
        srcs = srcs,
    )
    cc_sysprop_library(
        name = final_name,
        dep = ":" + wrapper_name,
        tags = ["manual"],
    )
    rule_func(
        name = test_name,
        target_under_test = final_name,
    )
    return test_name

def cc_sysprop_library_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _create_test_targets(
                "provides_correct_outputs",
                provides_correct_outputs_test,
            ),
            _create_test_targets(
                "provides_correct_outputs",
                provides_correct_outputs_multi_file_test,
                True,
            ),
            _create_test_targets(
                "provides_correct_ccinfo",
                provides_correct_ccinfo_test,
            ),
            _create_test_targets(
                "provides_correct_ccinfo",
                provides_correct_ccinfo_multi_file_test,
                True,
            ),
            _create_test_targets(
                "correct_args_test",
                correct_args_test,
            ),
            _create_test_targets(
                "correct_args_test",
                correct_args_multi_file_test,
                True,
            ),
        ],
    )
