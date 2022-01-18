"""
Copyright (C) 2021 The Android Open Source Project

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

load("//build/bazel/rules:cc_library_shared.bzl", "CcStubLibrariesInfo")
load("@bazel_skylib//rules:common_settings.bzl", "BuildSettingInfo")

ApexCcInfo = provider(
    "Info needed to use CC targets in APEXes",
    fields = {
        "lib_files": "File references to lib .so files produced by the CC target",
    },
)

# Return True if this target provides stubs that is equal to, or below, the
# APEX's min_sdk_level.
#
# These stable ABI libraries are intentionally omitted from APEXes as they are
# provided from another APEX or the platform.  By omitting them from APEXes, we
# ensure that there are no multiple copies of such libraries on a device.
def has_cc_stubs(target, ctx):
    if ctx.rule.kind != "_cc_library_shared_proxy":
        # only _cc_library_shared_proxy contains merged CcStubLibrariesInfo providers
        # (a provider aggregating CcStubInfo and CcShared_libraryInfo)
        return False

    if len(target[CcStubLibrariesInfo].infos) == 0:
        # Not all shared library targets have stubs
        return False

    # Minimum SDK version supported by the APEX that transitively depends on
    # this target.
    min_sdk_version = ctx.attr._min_sdk_version[BuildSettingInfo].value

    available_versions = []
    # Check that the shared library has stubs built for (at least) the
    # min_sdk_version of the APEX
    for stub_info in target[CcStubLibrariesInfo].infos:
        stub_version = stub_info["CcStubInfo"].version
        available_versions.append(stub_version)
        if stub_version <= min_sdk_version:
            return True

    fail("cannot find a stub lib version for min_sdk_level %s (apex)\navailable versions: %s (stub lib)"
         % (min_sdk_version, available_versions))

def _apex_cc_aspect_impl(target, ctx):
    shared_object_files = []

    if has_cc_stubs(target, ctx):
        # If this cc dep has stubs, do not return any files for the apex content.
        return [ApexCcInfo(lib_files = depset())]

    # Exclude the stripped and unstripped so files
    if ctx.rule.kind == "_cc_library_shared_proxy":
        for output_file in target[DefaultInfo].files.to_list():
            if output_file.extension == "so":
                shared_object_files.append(output_file)
        if hasattr(ctx.rule.attr, "shared"):
            shared_object_files.extend(ctx.rule.attr.shared[ApexCcInfo].lib_files.to_list())
    elif ctx.rule.kind == "cc_shared_library" and hasattr(ctx.rule.attr, "dynamic_deps"):
        # Propagate along the dynamic_deps edge
        for dep in ctx.rule.attr.dynamic_deps:
            shared_object_files.extend(dep[ApexCcInfo].lib_files.to_list())
    elif ctx.rule.kind == "stripped_shared_library" and hasattr(ctx.rule.attr, "src"):
        # Propagate along the src edge
        shared_object_files = ctx.rule.attr.src[ApexCcInfo].lib_files.to_list()

    return [
        ApexCcInfo(
            # TODO: Rely on a split transition across arches to happen earlier
            lib_files = depset(shared_object_files),
        ),
    ]

# This aspect is intended to be applied on a apex.native_shared_libs attribute
apex_cc_aspect = aspect(
    implementation = _apex_cc_aspect_impl,
    attrs = {
        "_min_sdk_version": attr.label(default = "//build/bazel/rules/apex:min_sdk_version"),
    },
    attr_aspects = ["dynamic_deps", "shared", "src"],
    # TODO: Have this aspect also propagate along attributes of native_shared_libs?
)
