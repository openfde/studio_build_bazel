"""Copyright (C) 2023 The Android Open Source Project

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

load("@bazel_skylib//lib:paths.bzl", "paths")
load("@bazel_skylib//lib:sets.bzl", "sets")
load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load("//build/bazel/rules/aconfig:aconfig_declarations.bzl", "aconfig_declarations")
load("//build/bazel/rules/aconfig:aconfig_value_set.bzl", "aconfig_value_set")
load("//build/bazel/rules/aconfig:aconfig_values.bzl", "aconfig_values")
load("//build/bazel/rules/java:java_aconfig_library.bzl", "java_aconfig_library")
load(
    "//build/bazel/rules/test_common:flags.bzl",
    "action_flags_present_only_for_mnemonic_test_with_config_settings",
)

action_flags_present_only_for_java_aconfig_library_test = action_flags_present_only_for_mnemonic_test_with_config_settings({
    "//command_line_option:platforms": "@//build/bazel/tests/products:aosp_arm64_for_testing_aconfig_release",
})

def _input_output_verification_test_impl(ctx):
    env = analysistest.begin(ctx)
    actions = [a for a in analysistest.target_actions(env) if a.mnemonic == ctx.attr.mnemonic]
    asserts.true(
        env,
        len(actions) == 1,
        "Action not found: %s" % actions,
    )
    package_root = ctx.label.package

    input_files = [paths.join(package_root, a) for a in ctx.attr.input_files]
    output_files = [paths.join(package_root, a) for a in ctx.attr.output_files]

    action = actions[0]

    if len(input_files) > 0:
        expected = sets.make(
            input_files,
        )
        actual = sets.make([
            file.short_path
            for file in action.inputs.to_list()
        ])
        asserts.true(
            env,
            sets.is_subset(expected, actual),
            "Not all input files are present %s %s" % (expected, actual),
        )

    if len(output_files) > 0:
        expected = sets.make(
            output_files,
        )
        actual = sets.make([
            file.short_path
            for file in action.outputs.to_list()
        ])
        asserts.true(
            env,
            sets.is_subset(expected, actual),
            "Not all output files are present %s %s" % (expected, actual),
        )

    return analysistest.end(env)

input_output_verification_test = analysistest.make(
    _input_output_verification_test_impl,
    attrs = {
        "mnemonic": attr.string(),
        "input_files": attr.string_list(),
        "output_files": attr.string_list(),
    },
)

def test_java_aconfig_library_action():
    name = "java_aconfig_library_action"
    package = "com.android.aconfig.test"
    aconfig_declarations_name = name + "_aconfig_declarations"

    aconfig_value_set(
        name = "aconfig.test.value_set",
        values = [":aconfig.test.values"],
        tags = ["manual"],
    )

    aconfig_values(
        name = "aconfig.test.values",
        package = package,
        srcs = [
            "test.textproto",
        ],
        tags = ["manual"],
    )

    aconfig_declarations(
        name = aconfig_declarations_name,
        package = package,
        srcs = ["test.aconfig"],
        tags = ["manual"],
    )

    java_aconfig_library(
        name = name,
        aconfig_declarations = [":" + aconfig_declarations_name],
        deps = ["//frameworks/libs/modules-utils/java:aconfig-annotations-lib"],
        target_compatible_with = ["//build/bazel/platforms/os:android"],
        tags = ["manual"],
    )

    test_name_compile_flags = name + "_test_compile_flags"
    action_flags_present_only_for_java_aconfig_library_test(
        name = test_name_compile_flags,
        target_under_test = name + "_gen",
        mnemonics = [
            "AconfigCompileJavaLib",
        ],
        expected_flags = [
            "create-java-lib",
            "--cache",
            "--out",
            "--mode",
        ],
    )

    test_name_zip_flags = name + "_test_zip_flags"
    action_flags_present_only_for_java_aconfig_library_test(
        name = test_name_zip_flags,
        target_under_test = name + "_gen",
        mnemonics = [
            "AconfigZipJavaLib",
        ],
        expected_flags = [
            "-write_if_changed",
            "-jar",
            "-o",
            "-C",
            "-D",
            "-symlinks=false",
        ],
    )

    test_name_compile_input_output = name + "_test_compile_input_output"
    input_output_verification_test(
        name = test_name_compile_input_output,
        target_under_test = name + "_gen",
        mnemonic = "AconfigCompileJavaLib",
        input_files = [
            "java_aconfig_library_action_aconfig_declarations/intermediate.pb",
        ],
        output_files = [
            "java_aconfig_library_action_gen/gen/tmp",
        ],
    )

    test_name_zip_input_output = name + "_test_zip_input_output"
    input_output_verification_test(
        name = test_name_zip_input_output,
        target_under_test = name + "_gen",
        mnemonic = "AconfigZipJavaLib",
        input_files = [
            "java_aconfig_library_action_gen/gen/tmp",
        ],
        output_files = [
            "java_aconfig_library_action_gen/gen/java_aconfig_library_action_gen.srcjar",
        ],
    )

    return [
        test_name_compile_flags,
        test_name_zip_flags,
        test_name_compile_input_output,
        test_name_zip_input_output,
    ]

def java_aconfig_library_test_suite(name):
    native.test_suite(
        name = name,
        tests = test_java_aconfig_library_action(),
    )
