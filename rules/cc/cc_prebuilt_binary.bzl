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
load(":stripped_cc_common.bzl", "common_strip_attrs", "stripped_impl")
load("@bazel_tools//tools/cpp:toolchain_utils.bzl", "find_cpp_toolchain")

CcPrebuiltBinaryInfo = provider(
    "Info needed for cc_prebuilt_binary modules",
    fields = {
        "src": "Source file of this prebuilt",
    },
)

def _cc_prebuilt_binary_impl(ctx):
    check = ctx.attr.check_elf_file
    out = stripped_impl(ctx)
    rets = [
        CcPrebuiltBinaryInfo(src = out),
        DefaultInfo(
            files = depset([out]),
            executable = out,
        ),
    ]
    if check:
        fake_out = ctx.actions.declare_file(out.path + ".fake")
        ctx.actions.run(
            inputs = ctx.files.src,
            tools = ctx.attr._check_elf_file_bin.files,
            executable = ctx.executable._check_elf_file_bin,
            arguments = [
                "--skip-bad-elf-magic",
                "--skip-unknown-elf-machine",
                out.path,
            ],
            outputs = [fake_out],
            mnemonic = "CheckElf",
        )
        rets += [OutputGroupInfo(_validation = depset([fake_out]))]
    return rets

cc_prebuilt_binary = rule(
    implementation = _cc_prebuilt_binary_impl,
    attrs = dict(
        common_strip_attrs,  # HACK: inlining common_strip_attrs
        src = attr.label(
            mandatory = True,
            allow_single_file = True,
        ),
        check_elf_file = attr.bool(default = True),
        _check_elf_file_bin = attr.label(
            cfg = "exec",
            executable = True,
            default = "//build/make/tools:check_elf_file",
        ),
    ),
    executable = True,
    provides = [CcPrebuiltBinaryInfo],
    toolchains = ["@bazel_tools//tools/cpp:toolchain_type"],
)
