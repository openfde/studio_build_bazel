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

load("//build/bazel/rules/java:versions.bzl", "java_versions")
load("//build/bazel/rules/common:sdk_version.bzl", "kind_from", "parse_api_level")

def _sdk_transition_impl(settings, attr):
    exec_platform = settings["//command_line_option:host_platform"]
    if all([exec_platform == platform for platform in settings["//command_line_option:platforms"]]):
        return {
            "//build/bazel/rules/java:version": str(java_versions.get_version()),
            "//build/bazel/rules/java:host_version": str(java_versions.get_version(attr.java_version)),
            "//build/bazel/rules/java/sdk:kind": settings["//build/bazel/rules/java/sdk:kind"],
            "//build/bazel/rules/java/sdk:api_level": settings["//build/bazel/rules/java/sdk:api_level"],
        }
    api_level = parse_api_level(attr.sdk_version)
    java_version = java_versions.get_version(attr.java_version, api_level)
    kind = kind_from(attr.sdk_version)

    return {
        "//build/bazel/rules/java:host_version": str(java_versions.get_version()),
        "//build/bazel/rules/java:version": str(java_version),
        "//build/bazel/rules/java/sdk:kind": kind,
        "//build/bazel/rules/java/sdk:api_level": api_level,
    }

sdk_transition = transition(
    implementation = _sdk_transition_impl,
    inputs = [
        "//command_line_option:host_platform",
        "//command_line_option:platforms",
        "//build/bazel/rules/java/sdk:kind",
        "//build/bazel/rules/java/sdk:api_level",
    ],
    outputs = [
        "//build/bazel/rules/java:version",
        "//build/bazel/rules/java:host_version",
        "//build/bazel/rules/java/sdk:kind",
        "//build/bazel/rules/java/sdk:api_level",
    ],
)
