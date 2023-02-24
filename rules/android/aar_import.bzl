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

"""Macro wrapping the aar_import for bp2build. """

load("@rules_android//rules:rules.bzl", _aar_import = "aar_import")
load("//build/bazel/rules/java:sdk_transition.bzl", "sdk_transition")

def aar_import(
        name = "",
        aar = [],
        sdk_version = None,
        deps = [],
        tags = [],
        target_compatible_with = [],
        visibility = None,
        **kwargs):
    lib_name = name + "_private"
    aar_import_sdk_transition(
        name = name,
        sdk_version = sdk_version,
        java_version = None,
        deps = lib_name,
        tags = tags,
        target_compatible_with = target_compatible_with,
        visibility = visibility,
    )

    _aar_import(
        name = lib_name,
        aar = aar,
        deps = deps,
        tags = tags + ["manual"],
        target_compatible_with = target_compatible_with,
        visibility = ["//visibility:private"],
        **kwargs
    )

def _aar_import_sdk_transition_impl(ctx):
    return [
        ctx.attr.deps[0][JavaInfo],
        ctx.attr.deps[0][AndroidLibraryResourceClassJarProvider],
        ctx.attr.deps[0][AndroidNativeLibsInfo],
        ctx.attr.deps[0][ProguardSpecProvider],
        ctx.attr.deps[0][AndroidIdeInfo],
        ctx.attr.deps[0][DefaultInfo],
    ]

aar_import_sdk_transition = rule(
    implementation = _aar_import_sdk_transition_impl,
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
        AndroidIdeInfo,
        AndroidLibraryResourceClassJarProvider,
        AndroidNativeLibsInfo,
        JavaInfo,
    ],
)
