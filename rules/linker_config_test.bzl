"""
Copyright (C) 2022 The Android Open Source Project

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
load("@bazel_skylib//lib:paths.bzl", "paths")
load("//build/bazel/rules:linker_config.bzl", "linker_config")

SRC = "foo.json"

def _test_impl(ctx):
    env = analysistest.begin(ctx)
    actions = analysistest.target_actions(env)
    asserts.equals(env, 1, len(actions), "expected  1 action got {}".format(actions))

    in_files = actions[0].inputs.to_list()
    asserts.true(env, len(in_files) > 0, "expected at least 1 input file got {}".format(in_files))
    out_files = actions[0].outputs.to_list()
    asserts.equals(env, 1, len(out_files), "expected 1 out dile  got {}".format(out_files))

    # check filenames
    asserts.equals(
        env,
        expected = SRC,
        actual = in_files[0].basename,
    )
    asserts.equals(
        env,
        expected = "linker.config.pb",
        actual = out_files[0].basename,
    )

    args = actions[0].argv
    asserts.equals(env, 6, len(args), "expected 4 args got {}".format(args))
    asserts.equals(env, "proto", args[1])
    asserts.equals(env, "-s", args[2])
    asserts.equals(env, "-o", args[4])
    return analysistest.end(env)

linker_config_test = analysistest.make(_test_impl)

def _test_actions():
    name = "linker_config_actions"
    test_name = name + "_test"
    # Rule under test

    linker_config(
        name = name,
        src = SRC,
        tags = ["manual"],
    )

    linker_config_test(
        name = test_name,
        target_under_test = name,
    )
    return test_name

def linker_config_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _test_actions(),
        ],
    )
