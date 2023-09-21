# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

load("@rules_testing//lib:analysis_test.bzl", "analysis_test", "test_suite")
load("@rules_testing//lib:truth.bzl", "matching")
load("//build/bazel/rules/sysprop:sysprop_library.bzl", "sysprop_library")
load(
    "//build/bazel/rules/test_common:paths.bzl",
    "get_output_and_package_dir_based_path",
    "get_package_dir_based_path",
)
load("//build/bazel/rules/test_common:truth.bzl", "expect_with_failure_expr")
load(":java_sysprop_library.bzl", "java_sysprop_library")

def _create_targets_under_test(name):
    sysprop_name = name + "_sysprop"
    sysprop_library(
        name = sysprop_name,
        srcs = [
            "foo.sysprop",
            "bar.sysprop",
        ],
        tags = ["manual"],
    )
    java_sysprop_library(
        name = name,
        dep = sysprop_name,
        tags = ["manual"],
    )

def _compile_action_providers_test_impl(ctx):
    env = analysistest.begin(ctx)

    target_under_test = analysistest.target_under_test(env)
    print(str(target_under_test[DefaultInfo]))
    return analysistest.end(env)

compile_action_providers_test = analysistest.make(_compile_action_providers_test_impl)

def test_compile_action_providers():
    name = "java_sysprop_library_providers"
    _create_targets_under_test(name)
    test_name = name + "_test"
    compile_action_providers_test(
        name = test_name,
        target_under_test = name,
    )

    return test_name

def _test_gen_action_args(name):
    target_name = name + "_gen_action_args"
    _create_targets_under_test(target_name)

    analysis_test(name, target = target_name, impl = _gen_action_args_test_impl)

def _gen_action_args_test_impl(env, target):
    actions = target.actions
    gen_actions = []
    [
        gen_actions.append(action) if action.mnemonic == "SyspropJava" else []
        for action in actions
    ]

    for action in gen_actions:
        name = ""
        if "foo.sysprop" in action.argv[2]:
            name = "foo"
        elif "bar.sysprop" in action.argv[2]:
            name = "bar"
        else:
            fail("neither expected source file was found in an action")

        action_cmds = action.argv[2].split("&&")

        rm_cmd_subject = expect_with_failure_expr(
            env,
            "rm command for {}".format(name),
        ).that_collection(action_cmds[0].strip().split(" "), expr = "")
        rm_cmd_subject.contains_exactly([
            "rm",
            "-rf",
            get_output_and_package_dir_based_path(
                env,
                "{}.sysprop.srcjar.tmp".format(name),
            ),
        ]).in_order()

        mkdir_cmd_subject = expect_with_failure_expr(
            env,
            "mkdir command for {}".format(name),
        ).that_collection(action_cmds[1].strip().split(" "), expr = "")
        mkdir_cmd_subject.contains_exactly([
            "mkdir",
            "-p",
            get_output_and_package_dir_based_path(
                env,
                "{}.sysprop.srcjar.tmp".format(name),
            ),
        ]).in_order()

        sysprop_cmd_subject = expect_with_failure_expr(
            env,
            "sysprop command for {}".format(name),
        ).that_collection(action_cmds[2].strip().split(" "), expr = "")
        sysprop_cmd_subject.contains_exactly_predicates([
            matching.str_endswith(
                "bin/system/tools/sysprop/bin/sysprop_java/sysprop_java",
            ),
            matching.equals_wrapper("--scope"),
            matching.equals_wrapper("internal"),
            matching.equals_wrapper("--java-output-dir"),
            matching.equals_wrapper(get_output_and_package_dir_based_path(
                env,
                "{}.sysprop.srcjar.tmp".format(name),
            )),
            matching.equals_wrapper(get_package_dir_based_path(
                env,
                "{}.sysprop".format(name),
            )),
        ]).in_order()

        expected_out_tmp_dir_path = get_output_and_package_dir_based_path(
            env,
            "{}.sysprop.srcjar.tmp".format(name),
        )
        zip_cmd_subject = expect_with_failure_expr(
            env,
            "soong_zip command for {}".format(name),
        ).that_collection(action_cmds[3].strip().split(" "), expr = "")
        zip_cmd_subject.contains_exactly_predicates([
            matching.str_endswith(
                "/build/soong/zip/cmd/soong_zip_/soong_zip",
            ),
            matching.equals_wrapper("-jar"),
            matching.equals_wrapper("-o"),
            matching.equals_wrapper(get_output_and_package_dir_based_path(
                env,
                "{}.sysprop.srcjar".format(name),
            )),
            matching.equals_wrapper("-C"),
            matching.equals_wrapper(expected_out_tmp_dir_path),
            matching.equals_wrapper("-D"),
            matching.equals_wrapper(expected_out_tmp_dir_path),
        ])

def java_sysprop_library_test_suite(name):
    test_suite(
        name = name,
        tests = [
            _test_gen_action_args,
        ],
    )
