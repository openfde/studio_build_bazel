"""
Copyright (C) 2022 The Android Open Source Project

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under thes License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
"""

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load("//build/bazel/rules/cc:cc_test.bzl", "cc_test")
load(":tradefed.bzl", "tradefed_deviceless_test")
load(
    "//build/bazel/rules/test_common:paths.bzl",
    "get_output_and_package_dir_based_path",
    # "get_package_dir_based_path",
)

def _test_impl(ctx):
    env = analysistest.begin(ctx)
    actions = analysistest.target_actions(env)

    actual_outputs = []
    for action in actions:
        for output in action.outputs.to_list():
            actual_outputs.append(output.path)

    expected_outputs = [
        "tradefed_test_" + ctx.attr.target_under_test.label.name + ".sh",
        ctx.attr.target_under_test.label.name + ".xml",
    ]

    for expected_output in expected_outputs:
        expected_output = get_output_and_package_dir_based_path(env, expected_output)
        asserts.true(
            env,
            expected_output in actual_outputs,
            "Expected: " + expected_output +
            " in outputs: " + str(actual_outputs),
        )
    return analysistest.end(env)

_test = analysistest.make(
    _test_impl,
)

def tradefed_cc_outputs(config_type):
    name = "tradefed_" + config_type

    cc_test_binary_name = name + "_binary"
    cc_test(
        name = cc_test_binary_name,
    )
    tradefed_deviceless_test(
        name = name,
        module_name = name,
        test = cc_test_binary_name,
        type = config_type,
    )

    # check for expected output files (config xml and .sh script)
    _test(
        name = name + "_test",
        target_under_test = name,
    )
    return name

def tradefed_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            tradefed_cc_outputs(config_type = "cc"),
            tradefed_cc_outputs(config_type = "cc_host"),
        ],
    )
