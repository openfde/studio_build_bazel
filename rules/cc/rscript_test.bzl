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

load("@bazel_skylib//lib:paths.bzl", "paths")
load("@bazel_skylib//lib:new_sets.bzl", "sets")
load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load(":rscript_to_cpp.bzl", "rs_flags", "rscript_to_cpp")
load("@soong_injection//cc_toolchain:constants.bzl", "constants")

SRCS = ["foo.rscript", "bar.fs"]
USER_FLAGS = ["userFlag1"]
# TODO test configuration settings with the rs flags

def _test_rscript_to_cpp_commands_impl(ctx):
    env = analysistest.begin(ctx)
    actions = analysistest.target_actions(env)
    # Command ${rsCmd} -o ${outDir} -reflect-c++ ${rsFlags} $in

    args = actions[0].argv
    asserts.true(env, len(args) >= 6)  ## need to check with rs flags
    asserts.equals(env, args[1], "-o")

    asserts.equals(env, args[2], paths.join(analysistest.target_bin_dir_path(env), ctx.label.package))
    asserts.equals(env, args[3], "-reflect-c++")

    # Check RS flags
    asserts.equals(env, args[4], "-Wall")
    asserts.equals(env, args[5], "-Werror")
    indx = 6
    asserts.equals(env, args[indx:indx + len(ctx.attr.user_flags)], ctx.attr.user_flags, "user defined flags")
    indx = indx + len(ctx.attr.user_flags)
    asserts.equals(env, args[indx], ctx.attr._expectedConfigFlag)

    for flag in constants.RsGlobalIncludes:
        asserts.equals(env, args[indx + 1:indx + 3], ["-I", flag], "Include statements")
        indx += 2

    rs_files = actions[0].inputs.to_list()[:-1]
    rs_files = [x.short_path for x in rs_files if x.extension in ["rscript", "fs"]]
    asserts.equals(env, rs_files, args[indx + 1:], "rs files")

    return analysistest.end(env)

rscript_to_cpp_commands_x86_test = analysistest.make(
    _test_rscript_to_cpp_commands_impl,
    attrs = {
        "user_flags": attr.string_list(),
        "_expectedConfigFlag": attr.string(default = "-m32"),
    },
    config_settings = {
        "//command_line_option:platforms": "@//build/bazel/platforms:android_x86",
    },
)

# TODO all 4
rscript_to_cpp_commands_x86_64_test = analysistest.make(
    _test_rscript_to_cpp_commands_impl,
    attrs = {
        "user_flags": attr.string_list(),
        "_expectedConfigFlag": attr.string(default = "-m64"),
    },
    config_settings = {
        "//command_line_option:platforms": "@//build/bazel/platforms:android_x86_64",
    },
)

rscript_to_cpp_commands_arm_test = analysistest.make(
    _test_rscript_to_cpp_commands_impl,
    attrs = {
        "user_flags": attr.string_list(),
        "_expectedConfigFlag": attr.string(default = "-m32"),
    },
    config_settings = {
        "//command_line_option:platforms": "@//build/bazel/platforms:android_arm",
    },
)

rscript_to_cpp_commands_arm64_test = analysistest.make(
    _test_rscript_to_cpp_commands_impl,
    attrs = {
        "user_flags": attr.string_list(),
        "_expectedConfigFlag": attr.string(default = "-m64"),
    },
    config_settings = {
        "//command_line_option:platforms": "@//build/bazel/platforms:android_arm64",
    },
)

def _test_rscript_to_cpp_commands():
    name = "rscript_to_cpp_commands"
    x86_test_name = name + "x86_test"
    x86_64_test_name = name + "x86_64_test"
    arm_test_name = name + "arm_test"
    arm64_test_name = name + "arm64_test"

    rscript_to_cpp(
        name = name,
        srcs = SRCS,
        flags = USER_FLAGS,
        tags = ["manual"],
    )

    rscript_to_cpp_commands_x86_test(
        name = x86_test_name,
        user_flags = USER_FLAGS,
        target_under_test = name,
    )

    rscript_to_cpp_commands_x86_64_test(
        name = x86_64_test_name,
        user_flags = USER_FLAGS,
        target_under_test = name,
    )

    rscript_to_cpp_commands_arm_test(
        name = arm_test_name,
        user_flags = USER_FLAGS,
        target_under_test = name,
    )

    rscript_to_cpp_commands_arm64_test(
        name = arm64_test_name,
        user_flags = USER_FLAGS,
        target_under_test = name,
    )
    return [x86_test_name, x86_64_test_name, arm_test_name, arm64_test_name]

def _test_rscript_to_cpp_actions_impl(ctx):
    env = analysistest.begin(ctx)
    actions = analysistest.target_actions(env)
    asserts.equals(env, 1, len(actions), "expected  1 action got {}".format(actions))

    in_files = [x.basename for x in actions[0].inputs.to_list()]

    for f in in_files:
        asserts.true(
            env,
            f in SRCS or paths.split_extension(f)[1] in [".rsh", ".h"] or f == "llvm-rs-cc",
            "Expected inputs to be in sources {} or .rsh/.h files or llvm-rs-cc but got {}".format(SRCS, f),
        )

    out_files = [x.basename for x in actions[0].outputs.to_list()]
    expected_outs = []
    for f in SRCS:
        expected_outs.append("ScriptC_" + paths.replace_extension(f, "") + ".cpp")
        expected_outs.append("ScriptC_" + paths.replace_extension(f, "") + ".h")

    asserts.set_equals(
        env,
        sets.make(expected_outs),
        sets.make(out_files),
        "Output: Expected {} but got {}".format(expected_outs, out_files),
    )

    return analysistest.end(env)

rscript_to_cpp_actions_test = analysistest.make(_test_rscript_to_cpp_actions_impl)

def _test_rscript_to_cpp_actions():
    name = "rscript_to_cpp_actions"
    test_name = name + "_test"

    rscript_to_cpp(
        name = name,
        srcs = SRCS,
    )

    rscript_to_cpp_actions_test(
        name = test_name,
        target_under_test = name,
    )
    return [test_name]

def rscript_to_cpp_test_suite(name):
    native.test_suite(
        name = name,
        tests =
            _test_rscript_to_cpp_commands() +
            _test_rscript_to_cpp_actions(),
    )
