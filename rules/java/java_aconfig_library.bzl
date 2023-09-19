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

load("@bazel_skylib//lib:paths.bzl", "paths")
load("//build/bazel/rules/aconfig:aconfig_declarations.bzl", "AconfigDeclarationsInfo")
load("//build/bazel/rules/java:library.bzl", "java_library")

def _java_aconfig_code_gen_rule_impl(ctx):
    gen_dir_str = paths.join(ctx.label.name, "gen")

    aconfig_declarations = ctx.attr.aconfig_declarations[AconfigDeclarationsInfo]
    gen_srcjar = ctx.actions.declare_file(paths.join(gen_dir_str, ctx.label.name + ".srcjar"))

    # TODO(b/301457407): find a solution for declare_directory.
    gen_srcjar_tmp = ctx.actions.declare_directory("tmp", sibling = gen_srcjar)

    intermediate_path = aconfig_declarations.intermediate_path

    mode = "production"
    if ctx.attr.test:
        mode = "test"

    args = ctx.actions.args()
    args.add("create-java-lib")
    args.add_all(["--mode", mode])
    args.add_all(["--cache", intermediate_path])
    args.add_all(["--out", gen_srcjar_tmp.path])

    ctx.actions.run(
        inputs = [intermediate_path],
        executable = ctx.executable._aconfig,
        outputs = [gen_srcjar_tmp],
        arguments = [args],
        tools = [
            ctx.executable._aconfig,
        ],
        mnemonic = "AconfigCompileJavaLib",
    )

    outputs = [gen_srcjar]
    args = ctx.actions.args()
    args.add("-write_if_changed")
    args.add("-jar")
    args.add("-o", gen_srcjar)
    args.add("-C", gen_srcjar_tmp.path)
    args.add("-D", gen_srcjar_tmp.path)
    args.add("-symlinks=false")

    ctx.actions.run(
        executable = ctx.executable._soong_zip,
        inputs = [gen_srcjar_tmp],
        outputs = outputs,
        arguments = [args],
        tools = [
            ctx.executable._soong_zip,
        ],
        mnemonic = "AconfigZipJavaLib",
    )

    return [
        DefaultInfo(files = depset(direct = outputs)),
    ]

_java_aconfig_code_gen = rule(
    implementation = _java_aconfig_code_gen_rule_impl,
    attrs = {
        "aconfig_declarations": attr.label(
            providers = [AconfigDeclarationsInfo],
            mandatory = True,
        ),
        "test": attr.bool(default = False),
        "_aconfig": attr.label(
            allow_single_file = True,
            executable = True,
            cfg = "exec",
            default = Label("//build/make/tools/aconfig:aconfig"),
        ),
        "_soong_zip": attr.label(
            executable = True,
            cfg = "exec",
            allow_single_file = True,
            default = Label("//build/soong/zip/cmd:soong_zip"),
        ),
    },
)

def java_aconfig_library(
        name,
        aconfig_declarations,
        deps = [],
        test = False,
        sdk_version = "system_current",
        **kwargs):
    gen_name = name + "_gen"

    _java_aconfig_code_gen(
        name = gen_name,
        aconfig_declarations = aconfig_declarations,
        test = test,
        tags = ["manual"],
    )

    java_library(
        name = name,
        srcs = [gen_name],
        deps = deps,
        sdk_version = sdk_version,
        **kwargs
    )
