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

load(":java_system_modules.bzl", "SystemInfo")
load(":sdk_transition.bzl", "sdk_transition")
load(":versions.bzl", "java_versions")

def _get_patch_module_arg(bin_dir, patch_module, srcs, compile_jars):
    if patch_module == "":
        return None

    top_level_dirs = {
        ".": True,
        bin_dir.path: True,
    }
    for src in srcs:
        # root is non-empty for generated files
        if src.root.path != "":
            top_level_dirs[src.root.path] = True
        else:
            dirs = src.short_path.split("/")
            if len(dirs) > 0 and dirs[0] != "":
                top_level_dirs[dirs[0]] = True
    paths = []
    for d in top_level_dirs:
        paths.append(d)
    for jar in compile_jars.to_list():
        paths.append(jar.path)

    return "--patch_module=%s=%s" % (patch_module, ":".join(paths))

def _java_core_library_impl(ctx):
    dep_java_infos = [d[JavaInfo] for d in ctx.attr.deps]
    dep_info = java_common.merge(dep_java_infos)

    javacopts = []
    javacopts.extend(ctx.attr.javacopts)

    patch_module = _get_patch_module_arg(ctx.bin_dir, ctx.attr.patch_module, ctx.files.srcs, dep_info.compile_jars)
    if patch_module:
        javacopts.append(patch_module)

    bootclasspath = None
    if ctx.attr.system_modules:
        system_info = ctx.attr.system_modules[SystemInfo]
        v = java_versions.get_version(ctx.attr.java_version)
        print((ctx.attr.name, ctx.attr.java_version, v))
        if v >= 9:
            bootclasspath = java_common.BootClassPathInfo(
                system = system_info.system,
            )
        else:
            bootclasspath = java_common.BootClassPathInfo(
                bootclasspath = [jar for jar in system_info.java_info.compile_jars.to_list()],
                system = None,
            )
    else:
        javacopts.append("--system=none")

    output = ctx.actions.declare_file(ctx.attr.name + ".jar")
    java_info = java_common.compile(
        ctx,
        output = output,
        source_files = ctx.files.srcs,
        bootclasspath = bootclasspath,
        deps = dep_java_infos,
        exports = [e[JavaInfo] for e in ctx.attr.exports],
        plugins = [p[JavaPluginInfo] for p in ctx.attr.plugins],
        resources = ctx.attr.resources,
        javac_opts = javacopts,
        neverlink = ctx.attr.neverlink,
        java_toolchain = ctx.toolchains["@bazel_tools//tools/jdk:toolchain_type"].java,
    )
    return [
        java_info,
        DefaultInfo(
            files = depset([output]),
            runfiles = ctx.runfiles(
                transitive_files = depset(transitive = [java_info.transitive_runtime_jars]),
            ),
        ),
    ]

java_core_library = rule(
    implementation = _java_core_library_impl,
    cfg = sdk_transition,
    attrs = {
        "_runtime": attr.label(
            default = Label("@bazel_tools//tools/jdk:current_java_runtime"),
            cfg = "exec",
            providers = [java_common.JavaRuntimeInfo],
        ),
        "srcs": attr.label_list(allow_files = [".java", ".srcjar"]),
        "deps": attr.label_list(
            providers = [JavaInfo],
            doc = "Libraries to be converted into a system module directory structure.",
        ),
        "exports": attr.label_list(
            providers = [JavaInfo],
            doc = "Libraries to be converted into a system module directory structure.",
        ),
        "javacopts": attr.string_list(),
        "java_version": attr.string(),
        "_sdk_version": attr.string(default = "none"),  # TODO
        "patch_module": attr.string(
        ),
        "system_modules": attr.label(
            providers = [SystemInfo],
        ),
        "plugins": attr.label_list(
            providers = [JavaPluginInfo],
            allow_files = True,
            cfg = "exec",
        ),
        "resources": attr.label_list(
            allow_files = True,
        ),
        "neverlink": attr.bool(),
        "_allowlist_function_transition": attr.label(
            default = "@bazel_tools//tools/allowlists/function_transition_allowlist",
        ),
        "_sdk_version_none": attr.bool(default = True),

        # TODO: b/276920604 - add permitted packages validation
        # "permitted_packages": attr.string_list()

        # TODO incorporate jarjar
        # TODO handle dexing
        # TODO handle hiddenapi
        # TODO required
        # TODO include srcs
    },
    toolchains = ["@bazel_tools//tools/jdk:toolchain_type"],
    fragments = ["java"],
    provides = [JavaInfo],
    doc = """Generates a system module directory from Java libraries.

Starting from version 1.9, Java requires a subset of java.* classes to be
provided via system modules. This rule encapsulates the set of steps necessary
to convert a jar file into the directory structure of system modules.
""",
)
