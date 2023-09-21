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

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load("//build/bazel/rules/sysprop:sysprop_library.bzl", "sysprop_library")
load("//build/bazel/rules/test_common:args.bzl", "get_arg_value")
load(
    "//build/bazel/rules/test_common:paths.bzl",
    "get_output_and_package_dir_based_path",
    "get_package_dir_based_path",
)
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

def _gen_action_correct_args_test_impl(ctx):
    env = analysistest.begin(ctx)

    actions = analysistest.target_actions(env)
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
            fail("neither expected source file was found in this action")
        print(name)
        action_cmds = action.argv[2].split("&&")

        rm_cmd_args = action_cmds[0].strip().split(" ")
        asserts.equals(
            env,
            "rm",
            rm_cmd_args[0],
            "First command was not rm for {}".format(name),
        )
        asserts.equals(
            env,
            "-rf",
            rm_cmd_args[1],
            "rm command did not have -rf for {}".format(name),
        )
        asserts.equals(
            env,
            get_output_and_package_dir_based_path(
                env,
                "{}.sysprop.srcjar.tmp".format(name),
            ),
            rm_cmd_args[2],
            "rm command had incorrect path to tmp output dir for {}".format(
                name,
            ),
        )

        mkdir_cmd_args = action_cmds[1].strip().split(" ")
        asserts.equals(
            env,
            "mkdir",
            mkdir_cmd_args[0],
            "Second command was not mkdir for {}".format(name),
        )
        asserts.equals(
            env,
            "-p",
            mkdir_cmd_args[1],
            "mkdir command did not have -p for {}".format(name),
        )
        asserts.equals(
            env,
            get_output_and_package_dir_based_path(
                env,
                "{}.sysprop.srcjar.tmp".format(name),
            ),
            mkdir_cmd_args[2],
            "mkdir command had incorrect path to tmp output dir for {}".format(
                name,
            ),
        )

        sysprop_cmd_args = action_cmds[2].strip().split(" ")
        asserts.true(
            env,
            sysprop_cmd_args[0].endswith(
                "bin/system/tools/sysprop/bin/sysprop_java/sysprop_java",
            ),
            "Sysprop command path was incorrect for {}: {}".format(
                name,
                sysprop_cmd_args[0],
            ),
        )
        asserts.equals(
            env,
            "internal",
            get_arg_value(sysprop_cmd_args, "--scope"),
            "Scope argument in sysprop cmd for {} was not internal".format(
                name,
            ),
        )
        java_out_dir_arg = get_arg_value(sysprop_cmd_args, "--java-output-dir")
        asserts.equals(
            env,
            get_output_and_package_dir_based_path(
                env,
                "{}.sysprop.srcjar.tmp".format(name),
            ),
            java_out_dir_arg,
            "Sysprop command arg --java-output-dir was incorrect for {}".format(
                name,
            ),
        )
        asserts.equals(
            env,
            get_package_dir_based_path(
                env,
                "{}.sysprop".format(name),
            ),
            sysprop_cmd_args[-1],
            "Sysprop input arg was incorrect for {}".format(name),
        )

        zip_cmd_args = action_cmds[3].strip().split(" ")
        asserts.true(
            env,
            zip_cmd_args[0].endswith(
                "/build/soong/zip/cmd/soong_zip_/soong_zip",
            ),
            "Zip command was incorrect for {}: {}".format(
                name,
                zip_cmd_args[0],
            ),
        )
        asserts.true(
            env,
            "-jar" in zip_cmd_args,
            "Zip command was missing -jar argument for {}".format(name),
        )
        asserts.equals(
            env,
            get_output_and_package_dir_based_path(
                env,
                "{}.sysprop.srcjar".format(name),
            ),
            get_arg_value(zip_cmd_args, "-o"),
            "Zip command output argument was incorrect for {}".format(name),
        )
        expected_out_tmp_dir_path = get_output_and_package_dir_based_path(
            env,
            "{}.sysprop.srcjar.tmp".format(name),
        )
        asserts.equals(
            env,
            expected_out_tmp_dir_path,
            get_arg_value(zip_cmd_args, "-C"),
            "Zip command -C argument was incorrect for {}".format(name),
        )
        asserts.equals(
            env,
            expected_out_tmp_dir_path,
            get_arg_value(zip_cmd_args, "-D"),
            "Zip command -D argument was incorrect for {}".format(name),
        )

    return analysistest.end(env)

gen_action_correct_args_test = analysistest.make(
    _gen_action_correct_args_test_impl,
)

def test_gen_action_correct_args():
    name = "java_sysprop_library_gen_action_correct_args"
    _create_targets_under_test(name)
    test_name = name + "_test"
    gen_action_correct_args_test(
        name = test_name,
        target_under_test = name,
    )

    return test_name

def java_sysprop_library_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            test_compile_action_providers(),
            test_gen_action_correct_args(),
        ],
    )
