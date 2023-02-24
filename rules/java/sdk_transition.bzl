# Copyright (C) 2022 The Android Open Source Project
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

load("//build/bazel/rules/java:versions.bzl", java_versions = "versions")
load("//build/bazel/product_config:utils.bzl", "java_sdk_platform_suffix")
load("//build/bazel/rules/common:sdk_version.bzl", "parse_api_level", "sdk_spec_from")

def _sdk_transition_impl(settings, attr):
    exec_platform = settings["//command_line_option:host_platform"]
    if all([exec_platform == platform for platform in settings["//command_line_option:platforms"]]):
        return {"//command_line_option:platforms": settings["//command_line_option:platforms"]}

    api_level = parse_api_level(attr.sdk_version)
    java_version = java_versions.get_version(attr.java_version, api_level)
    sdk_version = sdk_spec_from(attr.sdk_version)
    platform_suffix = java_sdk_platform_suffix(java_version, sdk_version)
    return {
        "//command_line_option:platforms": [
            str(platform).partition("__internal")[0] + platform_suffix
            for platform in settings["//command_line_option:platforms"]
        ],
    }

sdk_transition = transition(
    implementation = _sdk_transition_impl,
    inputs = ["//command_line_option:host_platform", "//command_line_option:platforms"],
    outputs = ["//command_line_option:platforms"],
)
