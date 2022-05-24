"""
Copyright (C) 2022 The Android Open Source Project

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

load("@bazel_skylib//rules:common_settings.bzl", "BuildSettingInfo")

SYSTEM_LIBRARIES = [
    "//bionic/libm:libm",
    "//bionic/libc:libc",
    "//bionic/libdl:libdl",
    "//bionic/linker:ld-android",
]

# Check if this target is specified as a direct dependency of the APEX,
# as opposed to a transitive dependency, as the transitivity impacts
# the files that go into an APEX.
def is_apex_direct_dep(target, ctx):
    apex_direct_deps = ctx.attr._apex_direct_deps[BuildSettingInfo].value
    return str(target.label) in apex_direct_deps

def _validate_apex_available(target, ctx):
    if "manual" in ctx.rule.attr.tags:
        return
    if "_protos_" in str(ctx.label):
        return
    if ctx.rule.kind in [
        "proto_library",
        "_cc_proto_sources_gen",
        "_prebuilt_file"]:
        return
    if str(ctx.label) in SYSTEM_LIBRARIES:
        return
    if "//apex_available:anyapex" in ctx.features:
        return
    # if is_apex_direct_dep(target, ctx):
        # min_sdk_version = ctx.attr._min_sdk_version[BuildSettingInfo].value
        # print(ctx.label, ctx.features)
    apex_name = ctx.attr._apex_name[BuildSettingInfo].value
    if apex_name not in ctx.features:
        print(apex_name)
        fail(ctx.label, ctx.rule.kind, ctx.features)
    else:
        print(ctx.label)

def _apex_validation_aspect_impl(target, ctx):
    _validate_apex_available(target, ctx)
    return []

# This aspect is intended to be applied on a apex.native_shared_libs attribute
apex_validation_aspect = aspect(
    implementation = _apex_validation_aspect_impl,
    attrs = {
        "_min_sdk_version": attr.label(default = "//build/bazel/rules/apex:min_sdk_version"),
        "_apex_name": attr.label(default = "//build/bazel/rules/apex:apex_name"),
        "_apex_direct_deps": attr.label(default = "//build/bazel/rules/apex:apex_direct_deps"),
    },
    attr_aspects = ["src", "deps", "implementation_deps", "dynamic_deps", "shared", "src"],
)
