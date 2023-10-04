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

load("@bazel_skylib//rules:common_settings.bzl", "BuildSettingInfo")
load("@rules_java//java:java_single_jar.bzl", "java_single_jar_attrs", "java_single_jar_impl")
load(
    "@rules_android//rules:utils.bzl",
    "get_android_sdk",
    "get_android_toolchain",
)
load("@rules_android//rules:java.bzl", "java")
load("@rules_android//rules:common.bzl", "common")
load("//build/bazel/rules/common:api.bzl", "api_from_product")
load("//build/bazel/rules/common:sdk_version.bzl", "sdk_version")
load("@rules_android//rules:utils.bzl", "utils")

def _java_single_dexed_jar_impl(ctx):
    parent_providers = [p for p in java_single_jar_impl(ctx) if type(p) != type(DefaultInfo())]
    api = api_from_product(struct(
        platform_sdk_final = ctx.attr._platform_sdk_final[BuildSettingInfo].value,
        platform_sdk_version = ctx.attr._platform_sdk_version[BuildSettingInfo].value,
        platform_sdk_codename = ctx.attr._platform_sdk_codename[BuildSettingInfo].value,
        platform_version_active_codenames = ctx.attr._platform_version_active_codenames[BuildSettingInfo].value,
    ))
    dexed_jar_name = ctx.attr.stem if ctx.attr.stem else ctx.label.name + ".dex.jar"
    dexed_jar = ctx.actions.declare_file(dexed_jar_name)
    android_jar = get_android_sdk(ctx).android_jar

    proguard_specs = depset(
        ctx.files.proguard_specs + ctx.files._global_aosp_proguard_specs,
        transitive = [dep.specs for dep in utils.collect_providers(ProguardSpecProvider, ctx.attr.deps)],
    )

    local_proguard_specs = ctx.attr.proguard_specs

    add_android_platform_build_flag = False
    if (sdk_version.is_stable(sdk_version.sdk_spec_from(ctx.attr.sdk_version))):
        add_android_platform_build_flag = True

    min_sdk_version = api.final_or_future(api.effective_version(
        sdk_version.api_level_string_with_fallback(
            ctx.attr.min_sdk_version,
            ctx.attr.sdk_version,
        ),
    ))
    if min_sdk_version == api.FUTURE_API_LEVEL:
        min_sdk_version = ctx.attr._platform_sdk_version[BuildSettingInfo].value
        add_android_platform_build_flag = True

    args = ctx.actions.args()
    args.add("--release")
    args.add("--min-api", min_sdk_version)
    if add_android_platform_build_flag:
        args.add("--android-platform-build")
    args.add("--output", dexed_jar)

    # TODO: add optimize attr and use d8 if not

    args.add_all(proguard_specs, before_each = "--pg-conf")
    args.add("--lib", android_jar)
    args.add(ctx.outputs.jar)  # jar to optimize + desugar + dex

    # TODO: b/ - force-proguard-compatibility
    # TODO: b/ - map ID templates https://source.corp.google.com/h/android/platform/superproject/main/+/main:build/soong/java/dex.go;l=322-328;drc=b716ceb832680df341f1644bb7c8c6b18862ff99

    java.run(
        ctx = ctx,
        host_javabase = common.get_host_javabase(ctx),
        executable = get_android_toolchain(ctx).r8.files_to_run,
        arguments = [args],
        inputs = [android_jar, ctx.outputs.jar] + proguard_specs.to_list(),
        outputs = [dexed_jar],
        mnemonic = "AndroidR8",
        progress_message = "R8 Optimizing, Desugaring, and Dexing %{label}",
    )
    return parent_providers + [DefaultInfo(files = depset([dexed_jar]))]

java_single_dexed_jar = rule(
    #    parent = java_single_jar,
    implementation = _java_single_dexed_jar_impl,
    attrs = java_single_jar_attrs | {
        "min_sdk_version": attr.string(),
        "sdk_version": attr.string(),
        "stem": attr.string(),
        "_global_aosp_proguard_specs": attr.label(
            allow_files = True,
            default = "//build/make/core:global_proguard_flags",
        ),
        "proguard_specs": attr.label_list(allow_files = True),
        "_platform_sdk_final": attr.label(
            default = "//build/bazel/product_config:platform_sdk_final",
            doc = "PlatformSdkFinal product variable",
        ),
        "_platform_sdk_version": attr.label(
            default = "//build/bazel/product_config:platform_sdk_version",
            doc = "PlatformSdkVersion product variable",
        ),
        "_platform_sdk_codename": attr.label(
            default = "//build/bazel/product_config:platform_sdk_codename",
            doc = "PlatformSdkCodename product variable",
        ),
        "_platform_version_active_codenames": attr.label(
            default = "//build/bazel/product_config:platform_version_active_codenames",
            doc = "PlatformVersionActiveCodenames product variable",
        ),
        "_host_javabase": attr.label(
            cfg = "exec",
            default = Label("@rules_android//tools/jdk:current_java_runtime"),
        ),
    },
    outputs = {
        "jar": "%{name}.jar",
    },
    toolchains = [
        "@rules_android//toolchains/android:toolchain_type",
        "@rules_android//toolchains/android_sdk:toolchain_type",
    ],
    fragments = ["android"],
)
