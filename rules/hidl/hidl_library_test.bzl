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
load(":hidl_library.bzl", "hidl_library", "HidlInfo")

PACKAGE_ROOT = "build/bazel/rules/hidl"
SRC_NAME = "src.hal"
DEP1_NAME = "dep1.hal"
DEP2_NAME = "dep2.hal"
DEP3_NAME = "dep3.hal"
ROOT = "android.hardware"
ROOT_INTERFACE_FILE = "//hardware/interfaces:current.txt"

def _test_hidl_info_simple_impl(ctx):
    env = analysistest.begin(ctx)
    target_under_test = analysistest.target_under_test(env)

    asserts.equals(
        env,
        expected = [
            paths.join(PACKAGE_ROOT, "src.hal"),
        ],
        actual = [
            file.short_path for file in
            target_under_test[HidlInfo].srcs.to_list()
        ],
    )

    asserts.equals(
        env,
        expected = [
            paths.join(PACKAGE_ROOT, DEP1_NAME),
            paths.join(PACKAGE_ROOT, DEP3_NAME),
            paths.join(PACKAGE_ROOT, DEP2_NAME),
            paths.join(PACKAGE_ROOT, SRC_NAME),
        ],
        actual = [
            file.short_path for file in
            target_under_test[HidlInfo].transitive_srcs.to_list()
        ],
    )

    asserts.equals(
        env,
        expected = [
            ROOT,
            Label(ROOT_INTERFACE_FILE),
        ],
        actual = [
            target_under_test[HidlInfo].root,
            target_under_test[HidlInfo].root_interface_file.label,
        ]
    )

    return analysistest.end(env)

hidl_info_simple_test = analysistest.make(
    _test_hidl_info_simple_impl,
)

def _test_hidl_info_simple():
    test_base_name = "hidl_info_simple"
    test_name = test_base_name + "_test"
    dep1 = test_base_name + "_dep1"
    dep2 = test_base_name + "_dep2"
    dep3 = test_base_name + "_dep3"

    hidl_library(
        name = test_base_name,
        srcs = [SRC_NAME],
        deps = [
            ":" + dep1,
            ":" + dep2
        ],
        root = ROOT,
        root_interface_file = ROOT_INTERFACE_FILE,
    )
    hidl_library(
        name = dep1,
        srcs = [DEP1_NAME],
        root = ROOT,
        root_interface_file = ROOT_INTERFACE_FILE,
    )
    hidl_library(
        name = dep2,
        srcs = [DEP2_NAME],
        deps = [
            ":" + dep3,
        ],
        root = ROOT,
        root_interface_file = ROOT_INTERFACE_FILE,
    )
    hidl_library(
        name = dep3,
        srcs = [DEP3_NAME],
        root = ROOT,
        root_interface_file = ROOT_INTERFACE_FILE,
    )
    hidl_info_simple_test(
        name = test_name,
        target_under_test = test_base_name,
    )

    return test_name

def hidl_library_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _test_hidl_info_simple(),
        ]
    )