"""
Copyright (C) 2023 The Android Open Source Project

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
load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load(":merged_txts.bzl", "merged_txts")
load(":sdk_library.bzl", "java_sdk_library")

SCOPE_TO_JAVA_SDK_LIBRARY_FILE = {
    "public": "sdk_public.txt",
    "system": "sdk_system.txt",
    "module-lib": "sdk_module_lib.txt",
    "system-server": "sdk_system_server.txt",
}

def _basic_merged_txts_test_impl(ctx):
    env = analysistest.begin(ctx)
    actions = analysistest.target_actions(env)
    merged_txts_target = analysistest.target_under_test(env)

    index = actions[0].argv.index("--api")

    # this verification makes sure indexes(index - 1 and index - 2) used in
    # the following verification are valid.
    asserts.true(
        env,
        index > 2,
        "Incorrect index of arg '--api', expected: > 2, got: {}".format(index),
    )

    asserts.equals(
        env,
        expected = paths.join(paths.dirname(ctx.build_file_path), ctx.attr.base),
        actual = actions[0].argv[index - 2],
        msg = "Base current.txt of scope {} is not correct".format(ctx.attr.scope),
    )

    asserts.equals(
        env,
        expected = paths.join(paths.dirname(ctx.build_file_path), SCOPE_TO_JAVA_SDK_LIBRARY_FILE[ctx.attr.scope]),
        actual = actions[0].argv[index - 1],
        msg = "java_sdk_libary current.txt of scope {} is not correct".format(ctx.attr.scope),
    )

    return analysistest.end(env)

basic_merged_txts_test = analysistest.make(
    _basic_merged_txts_test_impl,
    attrs = {
        "scope": attr.string(),
        "base": attr.string(),
    },
)

def test_generated_current_txt():
    name = "generated_current_txt_test"
    target_name = name + "_target"
    scope = "public"
    base = "non-updatable-current.txt"
    merged_txts(
        name = target_name,
        scope = scope,
        base = base,
        deps = ["dep1"],
        tags = ["manual"],
    )
    java_sdk_library(
        name = "dep1",
        public = SCOPE_TO_JAVA_SDK_LIBRARY_FILE[scope],
    )
    basic_merged_txts_test(
        name = name,
        target_under_test = target_name,
        scope = scope,
        base = base,
    )
    return name

def test_generated_system_current_txt():
    name = "generated_system_current_txt_test"
    target_name = name + "_target"
    scope = "system"
    base = "non-updatable-system-current.txt"
    merged_txts(
        name = target_name,
        scope = scope,
        base = base,
        deps = ["dep2"],
        tags = ["manual"],
    )
    java_sdk_library(
        name = "dep2",
        system = SCOPE_TO_JAVA_SDK_LIBRARY_FILE[scope],
    )
    basic_merged_txts_test(
        name = name,
        target_under_test = target_name,
        scope = scope,
        base = base,
    )
    return name

def test_generated_module_lib_current_txt():
    name = "generated_module_lib_current_txt_test"
    target_name = name + "_target"
    scope = "module-lib"
    base = "non-updatable-module-lib_current.txt"
    merged_txts(
        name = target_name,
        scope = scope,
        base = base,
        deps = ["dep3"],
        tags = ["manual"],
    )
    java_sdk_library(
        name = "dep3",
        module_lib = SCOPE_TO_JAVA_SDK_LIBRARY_FILE[scope],
    )
    basic_merged_txts_test(
        name = name,
        target_under_test = target_name,
        scope = scope,
        base = base,
    )
    return name

def test_generated_system_server_current_txt():
    name = "generated_system_server_current_txt_test"
    target_name = name + "_target"
    scope = "system-server"
    base = "non-updatable-system-server-current.txt"
    merged_txts(
        name = target_name,
        scope = scope,
        base = base,
        deps = ["dep4"],
        tags = ["manual"],
    )
    java_sdk_library(
        name = "dep4",
        system_server = SCOPE_TO_JAVA_SDK_LIBRARY_FILE[scope],
    )
    basic_merged_txts_test(
        name = name,
        target_under_test = target_name,
        scope = scope,
        base = base,
    )
    return name

def merged_txts_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            test_generated_current_txt(),
            test_generated_system_current_txt(),
            test_generated_module_lib_current_txt(),
            test_generated_system_server_current_txt(),
        ],
    )
