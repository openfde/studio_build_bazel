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
load("@rules_testing//lib:util.bzl", testing_util = "util")
load(":core_library.bzl", "java_core_library")
load(":import.bzl", "java_import")
load(":java_system_modules.bzl", "java_system_modules")

def _test_java_core_library_actions_impl(env, target):
    expected = env.ctx.attr.expected_args
    env.expect.that_target(target).action_named(
        "Javac",
    ).argv().contains(expected)

# def _test_java_core_library_no_system_module(name):

def _test_java_core_library_uses_system_module(name):
    import_name = name + "_import"
    system_module_name = name + "_sys_module"
    library_name = name + "_lib"
    testing_util.helper_target(
        java_import,
        name = import_name,
        jars = ["import.jar"],
    )
    testing_util.helper_target(
        java_system_modules,
        name = system_module_name,
        deps = [import_name],
    )
    testing_util.helper_target(
        java_core_library,
        name = library_name,
        system_modules = system_module_name,
    )
    analysis_test(
        name = name,
        impl = _test_java_core_library_actions_impl,
        attrs = {
            "expected_args": attr.string_list(),
        },
        attr_values = {
            "expected_args": ["--system"],
        },
        target = library_name,
    )

def java_core_library_test_suite(name):
    test_suite(
        name = name,
        tests = [
            _test_java_core_library_uses_system_module,
        ],
    )
