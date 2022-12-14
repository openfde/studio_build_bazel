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

load("//build/bazel/rules:hidl_file_utils.bzl", "LANGUAGE_JAVA_CONSTANTS", "hidl_file_utils")
load("//build/bazel/rules/hidl:hidl_library.bzl", "HidlInfo")
load("//build/bazel/rules/java:library.bzl", "java_library")

NAME_SUFFIX = "-java"
SRCS_SUFFIX = "-java_gen_java"

def _java_constants_hidl_code_gen_rule_impl(ctx):
    hidl_info = ctx.attr.dep[HidlInfo]
    outs = hidl_file_utils.generate_hidl_action(
        hidl_info,
        ctx.attr.language,
        ctx,
    )

    return [
        DefaultInfo(files = depset(direct = outs)),
    ]

_java_constants_hidl_code_gen = rule(
    implementation = _java_constants_hidl_code_gen_rule_impl,
    attrs = {
        "dep": attr.label(
            providers = [HidlInfo],
            doc = "hidl_library that exposes HidlInfo provider with *.hal files",
            mandatory = True,
        ),
        "language": attr.string(
            mandatory = True,
            values = ["java-constants"],
        ),
        "_hidl_gen": attr.label(
            allow_single_file = True,
            default = Label("//prebuilts/build-tools:linux-x86/bin/hidl-gen"),
            executable = True,
            cfg = "exec",
        ),
    },
    toolchains = ["@bazel_tools//tools/jdk:toolchain_type"],
)

def java_constants_hidl_library(
        name,
        interface,
        deps = [],
        min_sdk_version = "",
        tags = []):
    java_constants_name = _convert_to_java_constants_style(name, NAME_SUFFIX)
    java_constants_deps = [_convert_to_java_constants_style(dep, SRCS_SUFFIX) for dep in deps]

    print("jjjjjjjjjj", java_constants_name)
    _java_constants_hidl_code_gen(
        name = java_constants_name,
        dep = interface,
        language = LANGUAGE_JAVA_CONSTANTS,
        tags = ["manual"],
    )

    print("2222222")

    java_library(
        name = name,
        src = [":" + java_constants_name],
        deps = java_constants_deps
    )

def _convert_to_java_constants_style(name, suffix):
    # e.g. from "android.hardware.nfc@1.1" to:
    # name: "android.hardware.nfc-V1.1-java",
    # srcs: ":android.hardware.nfc-V1.1-java_gen_java",
    return name.replace("@", "-V") + suffix
