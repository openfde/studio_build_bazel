# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http:#www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

"""Macro wrapping the java_library for bp2build. """

load(":jarjar.bzl", "run_jarjar")
load(
    ":runtime_compile_time_jar_mapping_aspect.bzl",
    "RuntimeCompileTimeJarMappingInfo",
    "build_jar_mappings",
    "get_jar_pairs_from_java_info",
    "runtime_compile_time_jar_mapping_aspect",
)
load(":sdk_transition.bzl", "sdk_transition")

_sharded_java_library = experimental_java_library_export_do_not_use.sharded_java_library(
    default_shard_size = 0,
)

# TODO(b/277801336): document these attributes.
def java_library(
        name = "",
        srcs = [],
        deps = [],
        javacopts = [],
        sdk_version = None,
        jarjar_rules = None,
        java_version = None,
        javac_shard_size = None,
        errorprone_force_enable = None,
        tags = [],
        target_compatible_with = [],
        visibility = None,
        **kwargs):
    """ java_library macro wrapper that handles custom attrs needed in AOSP

    Args:
        name: name
        srcs: (list[Label]) srcs
        deps: (list[Label]) deps
        javacopts: (list[str]) javacopts
        sdk_version: (str) Android SDK version to compile against
        jarjar_rules: (Label) File containing jarjar rules
        java_version: (str) Version of javac to use to compile Java srcs
        javac_shard_size: javac_shard_size
        errorprone_force_enable: (bool) set this to true to always run Error Prone
            on this target (overriding the value of environment variable
            RUN_ERROR_PRONE). Error Prone can be force disabled for an individual
            module by adding the "-XepDisableAllChecks" flag to javacopts
        tags: (list[str]) tags
        target_compatible_with: (list[Label]) target_compatible_with
        visibility: visibility
        **kwargs: kwargs
    """
    opts = javacopts
    if errorprone_force_enable == None:
        # TODO (b/227504307) temporarily disable errorprone until environment variable is handled
        opts = opts + ["-XepDisableAllChecks"]

    if javac_shard_size:
        java_library_rule = _sharded_java_library
    else:
        java_library_rule = _java_library

    java_library_rule(
        name = name,
        srcs = srcs,
        deps = deps,
        javacopts = opts,
        jarjar_rules = jarjar_rules,
        jarjar_tool = "//external/jarjar:jarjar-binary" if jarjar_rules else None,
        java_version = java_version,
        sdk_version = sdk_version,
        tags = tags,
        target_compatible_with = target_compatible_with,
        visibility = visibility,
        **kwargs
    )

def _impl(ctx):
    providers = experimental_java_library_export_do_not_use.bazel_java_library_rule(
        ctx,
        ctx.files.srcs,
        ctx.attr.deps,
        ctx.attr.runtime_deps,
        ctx.attr.plugins,
        ctx.attr.exports,
        ctx.attr.exported_plugins,
        ctx.files.resources,
        ctx.attr.javacopts,
        ctx.attr.neverlink,
        ctx.files.proguard_specs,
        ctx.attr.add_exports,
        ctx.attr.add_opens,
    )

    if ctx.attr.jarjar_rules:
        target_java_info = providers["JavaInfo"]
        runtime_compile_time_jar_pairs = []
        for d in ctx.attr.deps + ctx.attr.exports:
            runtime_compile_time_jar_pairs.extend(
                d[RuntimeCompileTimeJarMappingInfo].transitive_runtime_compile_time_jar_mapping.to_list(),
            )
        runtime_compile_time_jar_pairs.extend(get_jar_pairs_from_java_info(ctx, target_java_info))
        #print(ctx.label.name, get_jar_pairs_from_java_info(ctx, target_java_info))

        transitive_runtime_to_compile_time_jar_mapping, transitive_compile_time_to_runtime_jar_mapping = build_jar_mappings(runtime_compile_time_jar_pairs)

        jarjar_java_info = run_jarjar(
            ctx,
            ctx.file.jarjar_rules,
            ctx.executable.jarjar_tool,
            target_java_info,
            [d[JavaInfo] for d in ctx.attr.deps],
            [d[JavaInfo] for d in ctx.attr.exports],
            transitive_runtime_to_compile_time_jar_mapping,
            transitive_compile_time_to_runtime_jar_mapping,
        )

        default_info_files = []
        for output in jarjar_java_info.java_outputs:
            default_info_files.append(output.class_jar)
            if output.source_jar:
                default_info_files.append(output.source_jar)

        providers["JavaInfo"] = jarjar_java_info
        providers["DefaultInfo"] = DefaultInfo(
            files = depset(default_info_files),
        )

    return providers.values()

_java_library = rule(
    implementation = _impl,
    attrs = (experimental_java_library_export_do_not_use.JAVA_LIBRARY_ATTRS |
             {
                 "deps": attr.label_list(
                     aspects = [runtime_compile_time_jar_mapping_aspect],
                 ),
                 "exports": attr.label_list(
                     aspects = [runtime_compile_time_jar_mapping_aspect],
                 ),
                 "jarjar_rules": attr.label(
                     allow_single_file = True,
                 ),
                 "jarjar_tool": attr.label(
                     # this can't be a private attribute because jarjar can't depend on itself
                     allow_files = True,
                     executable = True,
                     cfg = "exec",
                 ),
                 "java_version": attr.string(),
                 "sdk_version": attr.string(),
                 "_allowlist_function_transition": attr.label(
                     default = "@bazel_tools//tools/allowlists/function_transition_allowlist",
                 ),
             }),
    provides = [JavaInfo],
    outputs = {
        "classjar": "lib%{name}.jar",
        "sourcejar": "lib%{name}-src.jar",
    },
    fragments = ["java", "cpp"],
    toolchains = ["@bazel_tools//tools/jdk:toolchain_type"],
    cfg = sdk_transition,
)
