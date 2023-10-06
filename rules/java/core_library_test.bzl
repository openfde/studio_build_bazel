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
load("@rules_testing//lib:util.bzl", "TestingAspectInfo", testing_util = "util")
load(":core_library.bzl", "java_core_library")
load(":import.bzl", "java_import")
load(":java_system_modules.bzl", "java_system_modules")

def _test_java_core_library_actions_impl(env, target):
    action = env.expect.that_target(target).action_named(
        "Javac",
    )
    action.contains_at_least_args(env.ctx.attr.expected_args)

    for absent in env.ctx.attr.expected_absent_args:
        action.not_contains_arg(absent)

def _test_java_core_library_no_system_module(name):
    library_name = name + "_lib"
    testing_util.helper_target(
        java_core_library,
        name = library_name,
    )
    analysis_test(
        name = name,
        impl = _test_java_core_library_actions_impl,
        attrs = {
            "expected_args": attr.string_list(),
            "expected_absent_args": attr.string_list(),
        },
        attr_values = {
            "expected_args": ["--system=none"],
            "expected_absent_args": ["--system", "--bootclasspath"],
        },
        target = library_name,
    )

def _test_java_core_library_uses_system_module_impl(env, target):
    action = env.expect.that_target(target).action_named("Javac")
    action.contains_at_least_args([
        "--system",
    ])
    action.argv().contains_at_least_predicates([
        matching.str_endswith("import-ijar.jar"),
    ])
    action.not_contains_arg("--bootclasspath")
    action.not_contains_arg("--system=none")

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
        impl = _test_java_core_library_uses_system_module_impl,
        target = library_name,
    )

def _test_java_core_library_uses_system_module_pre_9_impl(env, target):
    action = env.expect.that_target(target).action_named("Javac")
    action.contains_at_least_args([
        "--bootclasspath",
    ])
    action.argv().contains_at_least_predicates([
        matching.str_endswith("import-ijar.jar"),
    ])
    action.not_contains_arg("--system")
    action.not_contains_arg("--system=none")

def _test_java_core_library_uses_system_module_pre_9(name):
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
        java_version = "1.8",
    )
    analysis_test(
        name = name,
        impl = _test_java_core_library_uses_system_module_pre_9_impl,
        target = library_name,
    )

def _test_java_core_library_patch_module_arg_impl(env, target):
    env.expect.that_target(target).action_named(
        "Javac",
    ).contains_at_least_args([
        "--patch_module=java.base=.:" + target[TestingAspectInfo].bin_path + ":build",
    ])

def _test_java_core_library_uses_patch_module(name):
    library_name = name + "_lib"
    genrule_name = name + "_gen"
    testing_util.helper_target(
        native.genrule,
        name = genrule_name,
        outs = ["baz.java"],
        cmd = "touch baz.java",
    )
    testing_util.helper_target(
        java_core_library,
        name = library_name,
        srcs = ["foo.java", "bar.java", genrule_name],
        patch_module = "java.base",
    )
    analysis_test(
        name = name,
        impl = _test_java_core_library_patch_module_arg_impl,
        target = library_name,
    )

def java_core_library_test_suite(name):
    test_suite(
        name = name,
        tests = [
            _test_java_core_library_no_system_module,
            _test_java_core_library_uses_system_module,
            _test_java_core_library_uses_system_module_pre_9,
            _test_java_core_library_uses_patch_module,
        ],
    )
