# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http:#www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

"""Macro wrapping the java_library for bp2build. """

load(
    "@rules_java//java:defs.bzl",
    _java_library = "java_library",
)
load("//build/bazel/rules/java:sdk_transition.bzl", "sdk_transition")

def java_library(
        name = "",
        srcs = [],
        deps = [],
        javacopts = [],
        sdk_version = None,
        java_version = None,
        target_compatible_with = [],
        visibility = [],
        **kwargs):
    lib_name = name + "_private"
    java_library_sdk_transition(
        name = name,
        sdk_version = sdk_version,
        java_version = java_version,
        deps = lib_name,
        target_compatible_with = target_compatible_with,
        visibility = visibility,
    )

    #    Disable the error prone check of HashtableContains by default. See https://errorprone.info/bugpattern/HashtableContains
    #    HashtableContains error is reported when compiling //external/bouncycastle:bouncycastle-bcpkix-unbundled
    opts = ["-Xep:HashtableContains:OFF"] + javacopts

    _java_library(
        name = lib_name,
        srcs = srcs,
        deps = deps,
        javacopts = opts,
        target_compatible_with = target_compatible_with,
        tags = ["manual"],
        visibility = ["//visibility:private"],
        **kwargs
    )

def _java_library_sdk_transition_impl(ctx):
    return [
        ctx.attr.deps[0][JavaInfo],
        ctx.attr.deps[0][InstrumentedFilesInfo],
        ctx.attr.deps[0][ProguardSpecProvider],
        ctx.attr.deps[0][OutputGroupInfo],
        ctx.attr.deps[0][DefaultInfo],
    ]

java_library_sdk_transition = rule(
    implementation = _java_library_sdk_transition_impl,
    attrs = {
        "deps": attr.label(
            cfg = sdk_transition,
            providers = [JavaInfo, InstrumentedFilesInfo, ProguardSpecProvider, OutputGroupInfo],
        ),
        "java_version": attr.string(),
        "sdk_version": attr.string(),
        "_allowlist_function_transition": attr.label(
            default = "@bazel_tools//tools/allowlists/function_transition_allowlist",
        ),
    },
    provides = [JavaInfo],
)
