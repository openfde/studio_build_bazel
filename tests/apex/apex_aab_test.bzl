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

load("//build/bazel/rules/apex:apex_aab.bzl", "apex_aab")

def apex_aab_test(name, apex, **kwargs):
    """Test expected contents/layout of the Bazel-built aab."""

    aab_name = name + "_apex_aab"
    apex_aab(
        name = aab_name,
        mainline_module = apex,
    )

    native.sh_test(
        name = name,
        srcs = ["apex_aab_test.sh"],
        deps = ["@bazel_tools//tools/bash/runfiles"],
        data = [
            "@bazel_tools//tools/zip:zipper",
            ":" + aab_name,
        ],
        args = [
            "$(location //build/bazel/tests/apex:" + aab_name + ")",
        ],
        target_compatible_with = ["//build/bazel/platforms/os:android"],
    )
