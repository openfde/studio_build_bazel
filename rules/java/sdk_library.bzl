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

load("//build/bazel/rules/java:java_api_contribution.bzl", "java_api_contribution")
load("//build/bazel/rules/java:library.bzl", "java_library")

def java_sdk_library(
        name = "",
        srcs = [],
        deps = [],
        javacopts = [],
        sdk_version = None,
        java_version = None,
        errorprone_force_enable = None,
        tags = [],
        target_compatible_with = [],
        visibility = None,
        impl_library_visibility = None,
        instrument = True,
        public = None,
        system = None,
        test = None,
        module_lib = None,
        system_server = None,
        **kwargs):
    """ java_sdk_library macro wrapper that handles custom attrs needed in AOSP """

    java_library(
        name = name + ".impl",
        srcs = srcs,
        deps = deps,
        javacopts = javacopts,
        sdk_version = sdk_version,
        java_version = java_version,
        errorprone_force_enable = errorprone_force_enable,
        tags = tags,
        target_compatible_with = target_compatible_with,
        visibility = visibility,
        **kwargs
    )

    java_api_contribution(
        name = name,
        public = public,
        system = system,
        test = test,
        module_lib = module_lib,
        system_server = system_server,
    )
