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

load("//build/bazel/rules/cc:cc_library_static.bzl", "cc_library_static")
load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")
load("//build/bazel/rules/cc:cc_binary.bzl", "cc_binary")
load("//build/bazel/rules/cc:cc_prebuilt_library_shared.bzl", "cc_prebuilt_library_shared")

package(default_visibility = ["//build/bazel:__subpackages__"])

cc_library_static(
    name = "foo_static",
    srcs = ["foo.cpp"],
)

cc_library_shared(
    name = "foo_shared",
    srcs = ["foo.cpp"],
)

cc_prebuilt_library_shared(
    name = "foo_prebuilt_library_shared",
    shared_library = "foo_shared.so",
)

cc_binary(
    name = "foo_binary",
    srcs = ["main.cpp"],
    dynamic_deps = ["foo_prebuilt_library_shared"],
)
