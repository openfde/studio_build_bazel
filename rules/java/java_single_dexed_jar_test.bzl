# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

"""Tests for java_single_dexed_jar.
"""

load("@rules_testing//lib:analysis_test.bzl", "analysis_test")
load("@rules_testing//lib:truth.bzl", "matching")
load("@rules_testing//lib:util.bzl", "util")
load(
    "//build/bazel/rules/test_common:paths.bzl",
    "get_output_and_package_dir_based_path_rt",
    "get_package_dir_based_path",
)
load(":java_single_dexed_jar.bzl", "java_single_dexed_jar")
load(":library.bzl", "java_library")

DexedLibDepInfo = provider(
    "Info about JavaInfo of transitive deps and relevant rule attributes",
    fields = {
        "label_to_runtime_jar": "map of label to runtime jar, for all labels in transitive deps.",
        "global_aosp_proguard_specs_size": "number of global proguard spec files in target",
    },
)

def _single_dexed_jar_test_aspect_impl(target, ctx):
    label_to_runtime_jar = {}
    global_aosp_proguard_specs_size = 0
    if JavaInfo in target:
        label_to_runtime_jar[target.label] = target[JavaInfo].java_outputs[0].class_jar
    if hasattr(ctx.rule.attr, "exports"):
        for export in ctx.rule.attr.exports:
            label_to_runtime_jar = label_to_runtime_jar | export[DexedLibDepInfo].label_to_runtime_jar
    if hasattr(ctx.rule.attr, "deps"):
        for dep in ctx.rule.attr.deps:
            label_to_runtime_jar = label_to_runtime_jar | dep[DexedLibDepInfo].label_to_runtime_jar
    if hasattr(ctx.rule.attr, "_global_aosp_proguard_specs"):
        global_aosp_proguard_specs_size = len(ctx.rule.files._global_aosp_proguard_specs)
    return DexedLibDepInfo(
        label_to_runtime_jar = label_to_runtime_jar,
        global_aosp_proguard_specs_size = global_aosp_proguard_specs_size,
    )

single_dexed_jar_tester_aspect = aspect(
    implementation = _single_dexed_jar_test_aspect_impl,
    attr_aspects = ["deps", "exports"],
    provides = [DexedLibDepInfo],
)

def _get_expected_deploy_jar(env, expected_stem):
    return get_package_dir_based_path(
        env,
        "{expected_stem}.jar".format(expected_stem = expected_stem),
    )

def _get_expected_dexed_jar(env, expected_stem):
    return get_package_dir_based_path(
        env,
        "dex/{expected_stem}.jar".format(expected_stem = expected_stem),
    )

def _make_java_single_dexed_jar(name, **kwargs):
    srcs = kwargs.pop("srcs", ["A.java"])
    sdk_version = kwargs.pop("sdk_version", "current")
    util.helper_target(
        java_single_dexed_jar,
        name = name,
        srcs = srcs,
        sdk_version = sdk_version,
        **kwargs
    )

def _make_java_library(name, **kwargs):
    util.helper_target(
        java_library,
        name = name,
        srcs = kwargs.get("srcs", ["A.java"]),
        sdk_version = kwargs.get("sdk_version", "current"),
        **kwargs
    )

def _deploy_jar_contents_analysis_test(name, target, expected_targets_in_deploy_jar):
    def _test_deploy_jar_contents_impl(env, target):
        label_to_runtime_jar = target[DexedLibDepInfo].label_to_runtime_jar
        env.expect.that_target(target).action_generating(
            _get_expected_deploy_jar(env, target.label.name),
        ).argv().contains_at_least(
            [
                label_to_runtime_jar[expected_target.label].path
                for expected_target in env.ctx.attr.expected_targets_in_deploy_jar
            ],
        )

    analysis_test(
        name = name,
        impl = _test_deploy_jar_contents_impl,
        target = target,
        attrs = {
            "expected_targets_in_deploy_jar": attr.label_list(),
        },
        attr_values = {
            "expected_targets_in_deploy_jar": expected_targets_in_deploy_jar,
        },
        extra_target_under_test_aspects = [single_dexed_jar_tester_aspect],
    )

def _test_deploy_jar_no_deps(name):
    target_name = name + "_subject"
    _make_java_single_dexed_jar(name = target_name)
    _deploy_jar_contents_analysis_test(
        name = name,
        target = target_name,
        expected_targets_in_deploy_jar = [
            target_name,
        ],
    )

def _test_deploy_jar_pure_exports(name):
    target_name = name + "_subject"
    exported_dep_name = target_name + "_exported_dep"
    _make_java_single_dexed_jar(name = target_name, srcs = [], exports = [exported_dep_name])
    _make_java_library(name = exported_dep_name)
    _deploy_jar_contents_analysis_test(
        name = name,
        target = target_name,
        expected_targets_in_deploy_jar = [
            exported_dep_name,
        ],
    )

def _test_deploy_jar_deps_and_exports(name):
    target_name = name + "_subject"
    dep_name = name + "_dep"
    transitive_dep_name = name + "_transitive_dep"
    exported_dep_name = target_name + "_exported_dep"
    _make_java_single_dexed_jar(name = target_name, deps = [dep_name], exports = [exported_dep_name])
    _make_java_library(name = exported_dep_name)
    _make_java_library(name = dep_name, deps = [transitive_dep_name])
    _make_java_library(name = transitive_dep_name)

    _deploy_jar_contents_analysis_test(
        name = name,
        target = target_name,
        expected_targets_in_deploy_jar = [
            target_name,
            dep_name,
            transitive_dep_name,
            exported_dep_name,
        ],
    )

def _dexing_action_type_analysis_test(name, target, expected_dexing_action_mnemonic):
    def _test_dexing_action_type(env, target):
        env.expect.that_target(target).action_generating(
            _get_expected_dexed_jar(env, expected_stem = target.label.name),
        ).mnemonic().equals(env.ctx.attr.expected_dexing_action_mnemonic)

    analysis_test(
        name = name,
        impl = _test_dexing_action_type,
        target = target,
        attrs = {"expected_dexing_action_mnemonic": attr.string()},
        attr_values = {
            "expected_dexing_action_mnemonic": expected_dexing_action_mnemonic,
        },
    )

def _test_unoptimized_dex(name):
    target_name = name + "_subject"
    _make_java_single_dexed_jar(name = target_name, optimize = False)
    _dexing_action_type_analysis_test(
        name = name,
        target = target_name,
        expected_dexing_action_mnemonic = "AndroidDexer",
    )

def _test_optimized_dex(name):
    target_name = name + "_subject"
    _make_java_single_dexed_jar(name = target_name, optimize = True)
    _dexing_action_type_analysis_test(
        name = name,
        target = target_name,
        expected_dexing_action_mnemonic = "AndroidR8",
    )

def _common_dexing_flags_analysis_test(name, target, expected_min_api, expect_android_platform_build):
    def _test_common_dexing_args_impl(env, target):
        expect_that_dexing_action = env.expect.that_target(target).action_generating(
            _get_expected_dexed_jar(env, expected_stem = target.label.name),
        )
        expect_that_dexing_action.contains_flag_values([("--min-api", env.ctx.attr.expected_min_api)])
        if env.ctx.attr.expect_android_platform_build:
            expect_that_dexing_action.has_flags_specified(["--android-platform-build"])

    analysis_test(
        name = name,
        target = target,
        impl = _test_common_dexing_args_impl,
        # Use a fixed testing platform to ensure stability
        # of product variables that affect sdk version handling.
        config_settings = {"//command_line_option:platforms": "@//build/bazel/tests/products:aosp_arm_for_testing"},
        attrs = {
            "expect_android_platform_build": attr.bool(),
            "expected_min_api": attr.string(),
        },
        attr_values = {
            "expect_android_platform_build": expect_android_platform_build,
            "expected_min_api": expected_min_api,
        },
    )

def _test_unstable_sdk_version_non_future_min_sdk_version(name):
    target_name = name + "_subject"
    _make_java_single_dexed_jar(name = target_name, sdk_version = "test_33", min_sdk_version = "32")
    _common_dexing_flags_analysis_test(
        name = name,
        target = target_name,
        expect_android_platform_build = True,
        expected_min_api = "32",
    )

def _test_stable_sdk_version_future_min_sdk_version(name):
    target_name = name + "_subject"
    _make_java_single_dexed_jar(name = target_name, sdk_version = "current")
    _common_dexing_flags_analysis_test(
        name = name,
        target = target_name,
        expect_android_platform_build = True,
        expected_min_api = "33",
    )

def _test_stable_sdk_version_non_future_min_sdk_version(name):
    target_name = name + "_subject"
    _make_java_single_dexed_jar(name = target_name, sdk_version = "current", min_sdk_version = "32")
    _common_dexing_flags_analysis_test(
        name = name,
        target = target_name,
        expect_android_platform_build = False,
        expected_min_api = "32",
    )

def _optimize_action_analysis_test(
        name,
        target,
        expect_proguard_compatibility,
        expected_libs,
        expected_proguard_flag_files):
    def _test_optimize_action_impl(env, target):
        expect_that_action = env.expect.that_target(target).action_generating(
            _get_expected_dexed_jar(env, expected_stem = target.label.name),
        )
        expect_that_action.mnemonic().equals("AndroidR8")

        if env.ctx.attr.expect_proguard_compatibility:
            expect_that_action.has_flags_specified(["--force-proguard-compatibility"])
        else:
            expect_that_action.not_contains_arg("--force-proguard-compatibility")

        label_to_runtime_jar = target[DexedLibDepInfo].label_to_runtime_jar
        expect_that_action.contains_flag_values(
            [
                ("--lib", label_to_runtime_jar[lib.label].path)
                for lib in env.ctx.attr.expected_libs
            ],
        )

        expect_that_pg_conf_args = expect_that_action.argv().transform(
            desc = "the list of --pg-conf arguments",
            loop = lambda c: [c[i + 1] for i, v in enumerate(c) if v == "--pg-conf"],
        )

        global_spec_size = target[DexedLibDepInfo].global_aosp_proguard_specs_size
        expect_that_pg_conf_args.has_size(len(expected_proguard_flag_files) + global_spec_size)
        expect_that_pg_conf_args.contains_at_least_predicates(
            [
                matching.str_matches(get_package_dir_based_path(env, proguard_flag_file))
                for proguard_flag_file in env.ctx.attr.expected_proguard_flag_files
            ],
        )

    analysis_test(
        name = name,
        target = target,
        impl = _test_optimize_action_impl,
        attrs = {
            "expect_proguard_compatibility": attr.bool(),
            "expected_libs": attr.label_list(),
            "expected_proguard_flag_files": attr.string_list(),
        },
        attr_values = {
            "expect_proguard_compatibility": expect_proguard_compatibility,
            "expected_libs": expected_libs,
            "expected_proguard_flag_files": expected_proguard_flag_files,
        },
        extra_target_under_test_aspects = [single_dexed_jar_tester_aspect],
    )

def _test_optimize_flags_no_deps(name):
    target_name = name + "_subject"
    _make_java_single_dexed_jar(
        name = target_name,
        optimize = True,
        proguard_compatibility = False,
        proguard_specs = ["proguard.flags"],
    )
    _optimize_action_analysis_test(
        name = name,
        target = target_name,
        expect_proguard_compatibility = False,
        expected_libs = [],
        expected_proguard_flag_files = ["proguard.flags"],
    )

def _test_optimize_flags_with_deps_and_exports(name):
    target_name = name + "_subject"
    dep_name = target_name + "_dep"
    export_name = target_name + "_export"
    transitive_dep_name = target_name + "_transitive_dep"
    neverlink_transitive_dep_name = target_name + "_neverlink_transitive_dep"
    neverlink_transitive_export_dep_name = target_name + "neverlink_transitive_export_dep"
    _make_java_single_dexed_jar(
        name = target_name,
        optimize = True,
        deps = [dep_name],
        exports = [export_name],
        proguard_specs = [target_name + ".flags"],
    )
    _make_java_library(
        name = dep_name,
        proguard_specs = [dep_name + ".flags"],
        deps = [transitive_dep_name, neverlink_transitive_dep_name],
    )
    _make_java_library(
        name = export_name,
        proguard_specs = [export_name + ".flags"],
        deps = [neverlink_transitive_export_dep_name],
    )
    _make_java_library(name = transitive_dep_name)
    _make_java_library(
        name = neverlink_transitive_dep_name,
        neverlink = True,
        proguard_specs = [neverlink_transitive_dep_name + ".flags"],
    )
    _make_java_library(
        name = neverlink_transitive_export_dep_name,
        neverlink = True,
        proguard_specs = [neverlink_transitive_export_dep_name + ".flags"],
    )
    _optimize_action_analysis_test(
        name = name,
        target = target_name,
        expect_proguard_compatibility = True,
        expected_libs = [neverlink_transitive_dep_name, neverlink_transitive_export_dep_name],
        expected_proguard_flag_files = [
            target_name + ".flags",
            dep_name + ".flags",
            export_name + ".flags",
            neverlink_transitive_dep_name + ".flags",
            neverlink_transitive_export_dep_name + ".flags",
        ],
    )

def _outputs_analysis_test(name, target, expected_stem):
    def _outputs_analysis_test_impl(env, target):
        env.expect.that_target(target).default_outputs().contains_exactly(
            [
                _get_expected_dexed_jar(env, env.ctx.attr.expected_stem),
                _get_expected_deploy_jar(env, env.ctx.attr.expected_stem),
                get_package_dir_based_path(env, "lib{name}.jar".format(name = target.label.name)),
            ],
        )

    analysis_test(
        name = name,
        target = target,
        impl = _outputs_analysis_test_impl,
        attrs = {"expected_stem": attr.string()},
        attr_values = {"expected_stem": expected_stem},
    )

def _test_outputs_with_stem(name):
    target_name = name + "_subject"
    _make_java_single_dexed_jar(name = target_name, stem = "stem")
    _outputs_analysis_test(
        name = name,
        target = target_name,
        expected_stem = "stem",
    )

def _test_outputs_no_stem(name):
    target_name = name + "_subject"
    _make_java_single_dexed_jar(name = target_name)
    _outputs_analysis_test(
        name = name,
        target = target_name,
        expected_stem = target_name,
    )

def java_single_dexed_jar_test_suite(name):
    tests = {
        "deploy_jar_no_deps": _test_deploy_jar_no_deps,
        "deploy_jar_pure_exports": _test_deploy_jar_pure_exports,
        "deploy_jar_deps_and_exports": _test_deploy_jar_deps_and_exports,
        "optimize_dex": _test_optimized_dex,
        "unoptimize_dex": _test_unoptimized_dex,
        "unstable_sdk_version_non_future_min_sdk_version": _test_unstable_sdk_version_non_future_min_sdk_version,
        "stable_sdk_version_future_min_sdk_version": _test_stable_sdk_version_future_min_sdk_version,
        "stable_sdk_version_non_future_min_sdk_version": _test_stable_sdk_version_non_future_min_sdk_version,
        "optimize_flags_no_deps": _test_optimize_flags_no_deps,
        "optimize_flags_with_deps_and_exports": _test_optimize_flags_with_deps_and_exports,
        "outputs_no_stem": _test_outputs_no_stem,
        "outputs_with_stem": _test_outputs_with_stem,
    }
    for test_name, test_function in tests.items():
        test_function(name = name + "_" + test_name)

    native.test_suite(
        name = name,
        tests = [name + "_" + test_name for test_name in tests.keys()],
    )
