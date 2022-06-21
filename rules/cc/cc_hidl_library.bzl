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

load("//build/bazel/rules:hidl_file_utils.bzl", "hidl_file_utils", "LANGUAGE_CC_HEADERS", "LANGUAGE_CC_SOURCES")
load(":cc_library_common.bzl", "create_ccinfo_for_includes")
load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")
load("//build/bazel/rules/cc:cc_library_static.bzl", "cc_library_static")
load("//build/bazel/rules/hidl:hidl_library.bzl", "HidlInfo")

def _cc_hidl_code_gen_rule_impl(ctx):
    hidl_info = ctx.attr.dep[HidlInfo]
    outs = hidl_file_utils.generate_hidl_action(
        hidl_info,
        ctx.attr.language,
        ctx,
        mnemonic = "CcHidlGen",
    )

    return [
        DefaultInfo(files = depset(direct = outs)),
        create_ccinfo_for_includes(ctx, includes = [ctx.label.name]),
    ]

_cc_hidl_code_gen = rule(
    implementation = _cc_hidl_code_gen_rule_impl,
    attrs = {
        "dep": attr.label(
            providers = [HidlInfo],
            doc = "hidl_library that exposes HidlInfo provider with *.hal files",
            mandatory = True,
        ),
        "language": attr.string(mandatory = True),
        "_hidl_gen": attr.label(
            allow_single_file = True,
            default = Label("//prebuilts/build-tools:linux-x86/bin/hidl-gen"),
            executable = True,
            cfg = "exec",
        ),
    },
    toolchains = ["@bazel_tools//tools/cpp:toolchain_type"],
)

def _cc_hidl_library(
        name,
        dep,
        dynamic_deps = [],
        shared = True):
    srcs_name = name + "_genc++"
    hdrs_name = name + "_genc++_headers"

    _cc_hidl_code_gen(
        name = srcs_name,
        dep = dep,
        language = LANGUAGE_CC_SOURCES,
    )

    _cc_hidl_code_gen(
        name = hdrs_name,
        dep = dep,
        language = LANGUAGE_CC_HEADERS,
    )

    common_dynamic_deps = [
        "//system/libhidl:libhidlbase",
        "//system/core/libutils:libutils",
    ]
    implementation_dynamic_deps = [
        "//system/logging/liblog:liblog",
        "//system/core/libcutils:libcutils",
    ]

    if shared:
        cc_library_shared(
            name = name,
            srcs = [":" + srcs_name],
            hdrs = [":" + hdrs_name],
            dynamic_deps = common_dynamic_deps + dynamic_deps,
            implementation_dynamic_deps = implementation_dynamic_deps,
            export_includes = [".", ":" + hdrs_name],
            local_includes = ["."],
        )
    else:
        cc_library_static(
            name = name,
            srcs = [":" + srcs_name],
            hdrs = [":" + hdrs_name],
            dynamic_deps = common_dynamic_deps + dynamic_deps,
            implementation_dynamic_deps = implementation_dynamic_deps,
            export_includes = [".", ":" + hdrs_name],
            local_includes = ["."],
        )

def cc_hidl_library_shared(
        name,
        dep,
        dynamic_deps = []):
    _cc_hidl_library(
        name,
        dep = dep,
        dynamic_deps = dynamic_deps,
        shared = True,
    )

def cc_hidl_library_static(
        name,
        dep,
        dynamic_deps = []):
    _cc_hidl_library(
        name,
        dep = dep,
        dynamic_deps = dynamic_deps,
        shared = False,
    )