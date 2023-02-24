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

"""android_library rule."""

load("//build/bazel/rules/java:sdk_transition.bzl", "sdk_transition")
load(
    "//build/bazel/rules/android/android_library_aosp_internal:rule.bzl",
    "android_library_aosp_internal_macro",
)
load("@rules_android//rules:providers.bzl", "StarlarkAndroidResourcesInfo")

def android_library(
        name,
        sdk_version = None,
        java_version = None,
        tags = [],
        target_compatible_with = [],
        visibility = None,
        **attrs):
    """ android_library macro wrapper that handles custom attrs needed in AOSP

    Args:
      name: the wrapper rule name.
      sdk_version: string representing which sdk_version to build against. See
      //build/bazel/rules/common/sdk_version.bzl for formatting and semantics.
      java_version: string representing which version of java the java code in this rule should be
      built with.
      tags, target_compatible_with and visibility have Bazel's traditional semantics.
      **attrs: Rule attributes
    """
    lib_name = name + "_private"
    android_library_sdk_transition(
        name = name,
        sdk_version = sdk_version,
        java_version = java_version,
        deps = lib_name,
        tags = tags,
        target_compatible_with = target_compatible_with,
        visibility = visibility,
    )

    android_library_aosp_internal_macro(
        name = lib_name,
        tags = tags + ["manual"],
        target_compatible_with = target_compatible_with,
        visibility = ["//visibility:private"],
        **attrs
    )

def _android_library_sdk_transition_impl(ctx):
    return [
        ctx.attr.deps[0][StarlarkAndroidResourcesInfo],
        ctx.attr.deps[0][AndroidLibraryResourceClassJarProvider],
        ctx.attr.deps[0][AndroidIdlInfo],
        ctx.attr.deps[0][DataBindingV2Info],
        ctx.attr.deps[0][JavaInfo],
        ctx.attr.deps[0][ProguardSpecProvider],
        ctx.attr.deps[0][AndroidProguardInfo],
        ctx.attr.deps[0][AndroidNativeLibsInfo],
        ctx.attr.deps[0][AndroidCcLinkParamsInfo],
        ctx.attr.deps[0][AndroidIdeInfo],
        ctx.attr.deps[0][InstrumentedFilesInfo],
        ctx.attr.deps[0][Actions],
        ctx.attr.deps[0][OutputGroupInfo],
        ctx.attr.deps[0][DefaultInfo],
    ]

android_library_sdk_transition = rule(
    implementation = _android_library_sdk_transition_impl,
    attrs = {
        "deps": attr.label(
            cfg = sdk_transition,
        ),
        "java_version": attr.string(),
        "sdk_version": attr.string(),
        "_allowlist_function_transition": attr.label(
            default = "@bazel_tools//tools/allowlists/function_transition_allowlist",
        ),
    },
    provides = [
        AndroidCcLinkParamsInfo,
        AndroidIdeInfo,
        AndroidIdlInfo,
        AndroidLibraryResourceClassJarProvider,
        AndroidNativeLibsInfo,
        JavaInfo,
    ],
)
