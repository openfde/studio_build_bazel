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
load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load(":library.bzl", "aidl_library", "AidlGenInfo")
load("//build/bazel/rules/java:aidl_library.bzl", "java_aidl_gen_aspect")

PACKAGE_ROOT = "build/bazel/rules/aidl"

def _test_include_dirs_are_transitive_impl(ctx):
    env = analysistest.begin(ctx)
    target_under_test = analysistest.target_under_test(env)

    asserts.equals(
        env,
        expected = [
            PACKAGE_ROOT,
            paths.join(PACKAGE_ROOT, "testing2"),
            paths.join(PACKAGE_ROOT, "testing"),
        ],
        actual = target_under_test[AidlGenInfo].include_dirs.to_list(),
    )

    return analysistest.end(env)

include_dirs_are_transitive_test = analysistest.make(_test_include_dirs_are_transitive_impl)

def _test_include_dirs_are_transitive():
    test_base_name = "include_dirs_are_transitive"
    test_name = test_base_name + "_test"
    aidl_dep = test_base_name + "_dependency"
    aidl_library(
        name = test_base_name,
        include_dirs = ["testing"],
        deps = [":" + aidl_dep],
        tags = ["manual"],
    )
    aidl_library(
        name = aidl_dep,
        include_dirs = ["testing2"],
        tags = ["manual"],
    )
    include_dirs_are_transitive_test(
        name = test_name,
        target_under_test = test_base_name,
    )
    return test_name

def _test_empty_srcs_aggregates_deps_impl(ctx):
    env = analysistest.begin(ctx)
    target_under_test = analysistest.target_under_test(env)

    asserts.equals(
        env,
        expected = [
            PACKAGE_ROOT,
            paths.join(PACKAGE_ROOT, "testing3"),
            paths.join(PACKAGE_ROOT, "testing4"),
            paths.join(PACKAGE_ROOT, "testing2"),
            paths.join(PACKAGE_ROOT, "testing"),
        ],
        actual = target_under_test[AidlGenInfo].include_dirs.to_list(),
    )

    asserts.equals(
        env,
        expected = [],
        actual = target_under_test[AidlGenInfo].srcs.to_list(),
    )

    asserts.equals(
        env,
        expected = [
            paths.join(PACKAGE_ROOT, "b.aidl"),
            paths.join(PACKAGE_ROOT, "c.aidl"),
            paths.join(PACKAGE_ROOT, "a.aidl"),
        ],
        actual = [
            file.short_path for file in
            target_under_test[AidlGenInfo].transitive_srcs.to_list()
        ],
    )

    return analysistest.end(env)

empty_srcs_aggregates_deps_test = analysistest.make(_test_empty_srcs_aggregates_deps_impl)

def _test_empty_srcs_aggregates_deps():
    test_base_name = "empty_srcs_aggregates_deps"
    test_name = test_base_name + "_test"

    aidl_dep1 = test_base_name + "_dependency1"
    aidl_dep2 = test_base_name + "_dependency2"
    aidl_dep3 = test_base_name + "_dependency3"

    aidl_library(
        name = test_base_name,
        include_dirs = ["testing"],
        deps = [":" + aidl_dep1],
        tags = ["manual"],
    )
    aidl_library(
        name = aidl_dep1,
        include_dirs = ["testing2"],
        srcs = ["a.aidl"],
        deps = [
            ":" + aidl_dep2,
            ":" + aidl_dep3,
        ],
        tags = ["manual"],
    )
    aidl_library(
        name = aidl_dep2,
        include_dirs = ["testing3"],
        srcs = ["b.aidl"],
        tags = ["manual"],
    )
    aidl_library(
        name = aidl_dep3,
        include_dirs = ["testing4"],
        srcs = ["c.aidl"],
        tags = ["manual"],
    )
    empty_srcs_aggregates_deps_test(
        name = test_name,
        target_under_test = test_base_name,
    )
    return test_name

def _test_transitive_srcs_contains_direct_and_transitive_srcs_impl(ctx):
    env = analysistest.begin(ctx)
    target_under_test = analysistest.target_under_test(env)

    asserts.equals(
        env,
        expected = [
            PACKAGE_ROOT,
            paths.join(PACKAGE_ROOT, "testing3"),
            paths.join(PACKAGE_ROOT, "testing4"),
            paths.join(PACKAGE_ROOT, "testing2"),
            paths.join(PACKAGE_ROOT, "testing"),
        ],
        actual = target_under_test[AidlGenInfo].include_dirs.to_list(),
    )

    asserts.equals(
        env,
        expected = [
            paths.join(PACKAGE_ROOT, "direct.aidl"),
        ],
        actual = [
            file.short_path for file in
            target_under_test[AidlGenInfo].srcs.to_list()
        ],
    )

    asserts.equals(
        env,
        expected = [
            paths.join(PACKAGE_ROOT, "b.aidl"),
            paths.join(PACKAGE_ROOT, "c.aidl"),
            paths.join(PACKAGE_ROOT, "a.aidl"),
            paths.join(PACKAGE_ROOT, "direct.aidl"),
        ],
        actual = [
            file.short_path for file in
            target_under_test[AidlGenInfo].transitive_srcs.to_list()
        ],
    )

    return analysistest.end(env)

transitive_srcs_contains_direct_and_transitive_srcs_test = analysistest.make(
    _test_transitive_srcs_contains_direct_and_transitive_srcs_impl,
)

def _test_transitive_srcs_contains_direct_and_transitive_srcs():
    test_base_name = "transitive_srcs_contains_direct_and_transitive_srcs"
    test_name = test_base_name + "_test"

    aidl_dep1 = test_base_name + "_dependency1"
    aidl_dep2 = test_base_name + "_dependency2"
    aidl_dep3 = test_base_name + "_dependency3"

    aidl_library(
        name = test_base_name,
        include_dirs = ["testing"],
        srcs = ["direct.aidl"],
        deps = [":" + aidl_dep1],
        tags = ["manual"],
    )
    aidl_library(
        name = aidl_dep1,
        include_dirs = ["testing2"],
        srcs = ["a.aidl"],
        deps = [
            ":" + aidl_dep2,
            ":" + aidl_dep3,
        ],
        tags = ["manual"],
    )
    aidl_library(
        name = aidl_dep2,
        include_dirs = ["testing3"],
        srcs = ["b.aidl"],
        tags = ["manual"],
    )
    aidl_library(
        name = aidl_dep3,
        include_dirs = ["testing4"],
        srcs = ["c.aidl"],
        tags = ["manual"],
    )
    transitive_srcs_contains_direct_and_transitive_srcs_test(
        name = test_name,
        target_under_test = test_base_name,
    )
    return test_name

def aidl_library_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _test_include_dirs_are_transitive(),
            _test_empty_srcs_aggregates_deps(),
            _test_transitive_srcs_contains_direct_and_transitive_srcs(),
        ]
    )
