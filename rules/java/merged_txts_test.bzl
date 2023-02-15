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

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load(":merged_txts.bzl", "merged_txts")
load(":sdk_library.bzl", "java_sdk_library")

SCOPES_TO_TEST = ["public", "system", "module-lib", "system-server"]

def _basic_merged_txts_test_impl(ctx):
    env = analysistest.begin(ctx)
    merged_txts_target = analysistest.target_under_test(env)

    asserts.equals(
        env,
        expected = ctx.attr.expected_name,
        actual = merged_txts_target[DefaultInfo].files.to_list()[0].basename,
        msg = "Merged current.txt of scope {} is not correct".format(ctx.attr.scope),
    )

    return analysistest.end(env)

basic_merged_txts_test = analysistest.make(
    _basic_merged_txts_test_impl,
    attrs = {
        "scope": attr.string(),
        "expected_name": attr.string(),
    },
)

def test_generated_current_txt():
    name = "generated_current_txt_test"
    target_name = name + "_target"
    scope = "public"
    merged_txts(
        name = target_name,
        base = "non-updatable-current.txt",
        deps = ["dep1"],
        tags = ["manual"],
    )
    java_sdk_library(
        name = "dep1",
    )
    basic_merged_txts_test(
        name = name,
        target_under_test = target_name,
        scope = scope,
        expected_name = target_name,
    )
    return name

def test_generated_system_current_txt():
    name = "generated_system_current_txt_test"
    target_name = name + "_target"
    scope = "system"
    merged_txts(
        name = target_name,
        base = "non-updatable-system-current.txt",
        deps = ["dep2"],
        tags = ["manual"],
    )
    java_sdk_library(
        name = "dep2",
    )
    basic_merged_txts_test(
        name = name,
        target_under_test = target_name,
        scope = scope,
        expected_name = target_name,
    )
    return name

def test_generated_module_lib_current_txt():
    name = "generated_module_lib_current_txt_test"
    target_name = name + "_target"
    scope = "module-lib"
    merged_txts(
        name = target_name,
        base = "non-updatable-module-lib_current.txt",
        deps = ["dep3"],
        tags = ["manual"],
    )
    java_sdk_library(
        name = "dep3",
    )
    basic_merged_txts_test(
        name = name,
        target_under_test = target_name,
        scope = scope,
        expected_name = target_name,
    )
    return name

def test_generated_system_server_current_txt():
    name = "generated_system_server_current_txt_test"
    target_name = name + "_target"
    scope = "system-server"
    merged_txts(
        name = target_name,
        base = "non-updatable-system-server-current.txt",
        deps = ["dep4"],
        tags = ["manual"],
    )
    java_sdk_library(
        name = "dep4",
    )
    basic_merged_txts_test(
        name = name,
        target_under_test = target_name,
        scope = scope,
        expected_name = target_name,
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
