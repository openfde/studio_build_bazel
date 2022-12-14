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

load("//build/bazel/rules:hidl_file_utils.bzl", "LANGUAGE_JAVA", "LANGUAGE_JAVA_CONSTANTS", "hidl_file_utils")
load("//build/bazel/rules/hidl:hidl_library.bzl", "HidlInfo")
load("//build/bazel/rules/java:library.bzl", "java_library")

NAME_SUFFIX = "-java"
SHARED_SUFFIX = "-java-shallow"
HIDL_SUFFIX = "-java_gen_java"

# TransitiveFiles = provider(fields = ["transitive_sources"])

#def get_transitive_srcs(srcs, deps):
#    return depset(
#        srcs,
#        transitive =

def _java_hidl_code_gen_rule_impl(ctx):
    hidl_info = ctx.attr.dep[HidlInfo]
    outs = hidl_file_utils.generate_hidl_action(
        hidl_info,
        ctx.attr.language,
        ctx,
    )

    print(outs[0])

    return [
        DefaultInfo(files = depset(direct = outs)),
        #        JavaInfo(
        #            compile_jar = outs[0],
        #            output_jar = outs[0],
        #        ),
    ]

_java_hidl_code_gen = rule(
    implementation = _java_hidl_code_gen_rule_impl,
    attrs = {
        "dep": attr.label(
            providers = [HidlInfo],
            doc = "hidl_library that exposes HidlInfo provider with *.hal files",
            mandatory = True,
        ),
        "language": attr.string(
            mandatory = True,
            values = ["java"],
        ),
        "_hidl_gen": attr.label(
            allow_single_file = True,
            default = Label("//prebuilts/build-tools:linux-x86/bin/hidl-gen"),
            executable = True,
            cfg = "exec",
            # providers = [JavaInfo],
        ),
        "_soong_zip": attr.label(
            allow_single_file = True,
            default = Label("//prebuilts/build-tools:linux-x86/bin/soong_zip"),
            executable = True,
            cfg = "exec",
        ),
    },
    toolchains = ["@bazel_tools//tools/jdk:toolchain_type"],
    fragments = ["java"],
    #    provides = [JavaInfo],
)

def java_hidl_library(
        name,
        interface,
        deps = [],
        tags = []):
    java_hidl_name = _convert_to_java_style(name, HIDL_SUFFIX)
    java_name = _convert_to_java_style(name, NAME_SUFFIX)
    java_shared_name = _convert_to_java_style(name, SHARED_SUFFIX)
    java_deps = [_convert_to_java_style(dep, NAME_SUFFIX) for dep in deps]

    #    print(name)
    #    print(interface)
    #    print(deps)

    _java_hidl_code_gen(
        name = java_hidl_name,
        dep = interface,
        language = LANGUAGE_JAVA,
        tags = ["manual"],
    )

    java_library(
        name = java_name,
        srcs = [java_hidl_name],
        deps = [
#            "//frameworks/base:hwbinder.stubs",
#            "//prebuilts/sdk:public_current_android_sdk_java_import",
        ],
        # min_sdk_version = "current",
        # exports = java_deps,
        tags = tags,
    )

#    java_library(
#        name = java_shared_name,
#        # srcs = [java_hidl_name],
#        deps = java_deps,
#        neverlink = True,
#        tags = tags
#    )

def _convert_to_java_style(name, suffix):
    # convert a string from "android.hardware.nfc@1.1" to:
    # "android.hardware.nfc-V1.1-java" or
    # "android.hardware.nfc-V1.1-java_gen_java", depends on the suffix given.
    return name.replace("@", "-V") + suffix
