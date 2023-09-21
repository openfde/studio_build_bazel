# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

load("//build/bazel/rules/java:sdk_transition.bzl", "sdk_transition")
load("//build/bazel/rules/sysprop:sysprop_library.bzl", "SyspropGenInfo")

# TODO: b/301122615 - Implement stubs rule and macro for both

_java_sysprop_library_attrs = {
    "dep": attr.label(mandatory = True),
    "java_version": attr.int(),
    "sdk_version": attr.string(default = "core_current"),
    # TODO: TBD - Add other possible stub libs
    "_platform_stubs": attr.label(
        default = "//system/tools/sysprop:sysprop-library-stub-platform",
    ),
    "_sysprop_java": attr.label(
        default = "//system/tools/sysprop:sysprop_java",
        executable = True,
        cfg = "exec",
    ),
    "_soong_zip": attr.label(
        default = "//build/soong/zip/cmd:soong_zip",
        executable = True,
        cfg = "exec",
    ),
    "_allowlist_function_transition": attr.label(
        default = "@bazel_tools//tools/allowlists/function_transition_allowlist",
    ),
}

def _gen_java(
        ctx,
        srcs,
        scope):
    outputs = []
    all_srcs = []
    [all_srcs.extend(src.files.to_list()) for src in srcs]
    for src_file in all_srcs:
        output_srcjar_file = ctx.actions.declare_file(
            "%s.srcjar" % src_file.short_path,
        )
        gen_args = ctx.actions.args()
        output_tmp_dir = ctx.actions.declare_directory(
            "%s.tmp" % output_srcjar_file.short_path,
        )
        output_java_file = ctx.actions.declare_file(
            "%s/%s.java" % (output_tmp_dir, src_file.basename),
        )
        gen_args.add("--scope", scope)
        gen_args.add("--java-output-dir", output_tmp_dir.path)
        gen_args.add(src_file.path)
        ctx.actions.run(
            executable = ctx.executable._sysprop_java,
            arguments = [gen_args],
            inputs = [src_file],
            outputs = [output_java_file],
            mnemonic = "syspropjava",
            progress_message = "Generating sources from %s" % (
                src_file.short_path
            ),
        )

        zip_args = ctx.actions.args()
        zip_args.add("-jar")
        zip_args.add("-o", output_srcjar_file)
        zip_args.add("-C", output_tmp_dir.path)
        zip_args.add("-D", output_tmp_dir.path)
        ctx.actions.run(
            executable = ctx.executable._soong_zip,
            arguments = [zip_args],
            inputs = [output_tmp_dir],
            outputs = [output_srcjar_file],
            mnemonic = "syspropjavazip",
            progress_message = "Zipping generated sources from %s" % (
                src_file.short_path
            ),
        )
        outputs.append(output_srcjar_file)
    return outputs

def _compile_java(
        name,
        ctx,
        srcs,
        deps):
    out_jar = ctx.actions.declare_file("%s.jar" % name)
    java_info = java_common.compile(
        ctx,
        source_jars = srcs,
        deps = deps,
        output = out_jar,
        java_toolchain = ctx.toolchains["@bazel_tools//tools/jdk:toolchain_type"].java,
    )
    return java_info

def _java_sysprop_library_impl(ctx):
    gen_srcjars = _gen_java(
        ctx,
        ctx.attr.dep[SyspropGenInfo].srcs,
        "internal",  # TODO: b/TBD - Determine based on props
    )

    return _compile_java(
        ctx.attr.name,
        ctx,
        gen_srcjars,
        # TODO: b/TBD - Determine based on props
        ctx.attr._platform_stubs[JavaInfo],
    )

java_sysprop_library = rule(
    implementation = _java_sysprop_library_impl,
    doc = """
    Generates java sources from the sources in the supplied sysprop_library
    target and compiles them into a jar.
    """,
    cfg = sdk_transition,  # TODO: b/301122615 - Make stub validation transition
    attrs = _java_sysprop_library_attrs,
    provides = [JavaInfo],
)
