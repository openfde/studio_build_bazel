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

load(
    ":cc_library_common.bzl",
    "add_lists_defaulting_to_none",
    "parse_sdk_version",
    "system_dynamic_deps_defaults",
    "system_static_deps_defaults",
)
load(":stripped_cc_common.bzl", "stripped_impl")

PrebuiltBinaryInfo = provider(
    "Info needed for prebuilt_binary modules",
    fields = {
        "src": "Source file of this prebuilt",
        "check_elf_files": "Whether to run check_elf_files on this binary",
    },
)

def _prebuilt_binary_impl(ctx):
    src = ctx.attr.src
    deps = depset(["//build/make/tools:check_elf_file"], transitive = [depset(src)])
    out = stripped_impl(
        src = src,
        none = ctx.attr.no_strip,
    )
    return [
        PrebuiltBinaryInfo(
            src = out,
            check_elf_files = ctx.attr.check_elf_files,
        ),
        DefaultInfo(
            files = depset([out]),
            executable = True,
        ),
    ]

prebuilt_binary = rule(
    implementation = _prebuilt_binary_impl,
    attrs = dict(
        src = attr.label(
            mandatory = True,
            allow_single_file = True,
        ),
        no_strip = attr.bool(default = False),
        check_elf_files = attr.bool(default = True),
    ),
    executable = True,
    provides = [PrebuiltBinaryInfo],
    toolchains = ["@bazel_tools//tools/cpp:toolchain_type"],
)
