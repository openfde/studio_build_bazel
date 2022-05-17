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

load("@bazel_skylib//lib:paths.bzl", "paths")
load("//build/bazel/rules/java:library.bzl", "java_library")

AidlGenInfo = provider(fields = ["srcs",  "imports", "include_dirs", "flags"])

def _aidl_library_rule_impl(ctx):
    imports = []
    include_dirs = list(ctx.attr.include_dirs)
    aidl_import_infos = [d[AidlGenInfo] for d in ctx.attr.deps + ctx.attr.includes]
    for info in aidl_import_infos:
        imports.extend(info.srcs.to_list())
        imports.extend(info.imports.to_list())
        include_dirs.extend(info.include_dirs)

    return [
        DefaultInfo(files = depset(ctx.files.srcs)),
        AidlGenInfo(
            srcs = depset(ctx.files.srcs),
            imports = depset(imports),
            include_dirs = include_dirs,
            flags = [],
        ),
    ]

aidl_library = rule(
    implementation = _aidl_library_rule_impl,
    attrs = {
        "srcs": attr.label_list(
            allow_files = [".aidl"],
            mandatory = True,
        ),
        "includes": attr.label_list(
            mandatory = False,
            providers = [AidlGenInfo],
        ),
        "deps": attr.label_list(
            mandatory = False,
            providers = [AidlGenInfo],
        ),
        "include_dirs": attr.string_list(
            mandatory = False,
        ),
        "flags": attr.string_list(
            mandatory = False,
        ),
        "java_deps": attr.label_list(
            mandatory = False,
            providers = [JavaInfo],
        )
    },
    provides = [AidlGenInfo],
)

def _aidl_bindings_gen(
    ctx,
    lang,
    aidl_src_infos
):
    ext = ""
    if lang == "java":
        ext = ".java"
    elif lang == "cpp":
        ext = ".cpp"
    elif lang == "rust":
        ext = ".rs"
    else:
        print("ERROR")

    imports = []
    include_dirs = []
    srcs = []
    for info in aidl_src_infos:
        srcs.extend(info.srcs.to_list())
        imports.extend(info.imports.to_list())
        include_dirs.extend(info.include_dirs)

    out_files = []
    for aidl_file in srcs:
        out_filename = paths.replace_extension(aidl_file.basename, ext)
        out_file = ctx.actions.declare_file(out_filename, sibling=aidl_file)
        out_files.append(out_file)

        args = ctx.actions.args()
        args.add_all(["-I " + i for i in include_dirs])
        args.add("--structured")
        args.add(aidl_file.path)
        if lang != "java":
            args.add_all(["--lang", lang])
            args.add_all(["--out", out_file.dirname])
        else:
            # why do I have to use this full path instead of the relative path?
            args.add(out_file)

        #inputs = depset(
        #    direct = [[s for s in srcs]],
        #    transitive = [depset([i for i in imports])],
        #)

        ctx.actions.run(
            inputs = srcs + imports,
            outputs = [out_file],
            arguments = [args],
            progress_message = "Generating {} AIDL binding from {}".format(lang, aidl_file.short_path),
            executable = ctx.executable._aidl_tool,
        )

    return out_files

def _java_aidl_gen_aspect(target, ctx):
    out_files = _aidl_bindings_gen(ctx, "java", [target[AidlGenInfo]])
    java_deps = [
        d[JavaInfo] for d in ctx.rule.attr.deps +
        ctx.rule.attr.java_deps +
        ctx.attr._sdk_dependency
    ]
    out_jar = ctx.actions.declare_file(target.label.name + "-aidl-gen.jar")
    java_info = java_common.compile(
        ctx,
        source_files = out_files,
        deps = java_deps,
        output = out_jar,
        java_toolchain = ctx.toolchains["@bazel_tools//tools/jdk:toolchain_type"].java,
    )
    return [java_info]

java_aidl_gen_aspect = aspect(
    implementation = _java_aidl_gen_aspect,
    attr_aspects = ["deps"],
    attrs = {
        "_aidl_tool": attr.label(
            allow_files = True,
            executable = True,
            cfg = "exec",
            default = Label("//prebuilts/build-tools:linux-x86/bin/aidl"),
        ),
        "_sdk_dependency": attr.label_list(
            default = ["//prebuilts/sdk:public_current_android_sdk_java_import"],
            providers = [JavaInfo],
        )
    },
    toolchains = ["@bazel_tools//tools/jdk:toolchain_type"],
    fragments = ["java"],
    provides = [JavaInfo],
)

def _java_aidl_library_rule_impl(ctx):
    return [
        java_common.merge([d[JavaInfo] for d in ctx.attr.deps])
    ]

java_aidl_library = rule(
    implementation = _java_aidl_library_rule_impl,
    attrs = {
        "deps": attr.label_list(
            providers = [AidlGenInfo],
            aspects = [java_aidl_gen_aspect],
        ),
    },
    provides = [JavaInfo],
)

_allowed_backends = ["java", "cpp", "rust", "ndk"]

def aidl_interface(
    name,
    versions = ["1"],
    deps = None,
    includes = None,
    include_dirs = None,
    srcs = None,
    java_deps = None,
    backends = _allowed_backends,
):
    for b in backends:
        if b not in _allowed_backends:
            print("disallowed backend", b)

    if len(versions) == 0:
        print("cannot have empty versions attribute. specify at least one version, or remove attribute")

    for v in versions:
        versioned_name = name + "-V" + v
        aidl_src_dir = "aidl_api/{}/{}".format(name, v)

        aidl_library(
            name = versioned_name,
            deps = deps,
            includes = includes,
            include_dirs = [native.package_name() + "/" + aidl_src_dir],
            srcs = native.glob([aidl_src_dir + "/**/*.aidl"]),
            java_deps = java_deps,
        )

        if "java" in backends:
            java_aidl_library(
                name = versioned_name + "-java",
                deps = [":" + versioned_name],
            )

    # Create aliases for the latest version
    last_version_name = name + "-V" + versions[-1]
    latest_name = name + "-latest"
    native.alias(
        name = name,
        actual = ":" + last_version_name
    )
    native.alias(
        name = latest_name,
        actual = ":" + last_version_name
    )
    for b in backends:
        language_binding_name = last_version_name + "-" + b
        native.alias(
            name = name + "-" + b,
            actual = ":" + language_binding_name
        )
        native.alias(
            name = latest_name + "-" +b,
            actual = ":" + language_binding_name
        )
