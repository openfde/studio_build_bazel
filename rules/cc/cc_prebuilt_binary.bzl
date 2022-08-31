"""Copyright (C) 2022 The Android Open Source Project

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

load(":stripped_cc_common.bzl", "common_strip_attrs", "stripped_impl")

def _cc_prebuilt_binary_impl(ctx):
    stripped = stripped_impl(ctx)
    return [
        DefaultInfo(
            files = depset([stripped]),
            executable = stripped,
        ),
    ]

cc_prebuilt_binary = rule(
    implementation = _cc_prebuilt_binary_impl,
    attrs = dict(
        common_strip_attrs,  # HACK: inlining common_strip_attrs
        src = attr.label(
            mandatory = True,
            allow_single_file = True,
        ),
    ),
    executable = True,
    toolchains = ["@bazel_tools//tools/cpp:toolchain_type"],
)
