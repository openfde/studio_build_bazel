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

AidlGenInfo = provider(
    fields = [
        "srcs",
        "hdrs",
        "transitive_srcs",
        "transitive_include_dirs",
        "flags",
    ],
)

def _aidl_library_rule_impl(ctx):
    transitive_srcs = []
    transitive_include_dirs = []

    aidl_import_infos = [d[AidlGenInfo] for d in ctx.attr.deps]
    for info in aidl_import_infos:
        transitive_srcs.append(info.transitive_srcs)
        transitive_include_dirs.append(info.transitive_include_dirs)

    if ctx.attr.include_dir == "":
        direct_include_dir = ctx.label.package
    else:
        direct_include_dir = paths.join(ctx.label.package, ctx.attr.include_dir)

    srcs = ctx.files.srcs
    hdrs = ctx.files.hdrs

    return [
        DefaultInfo(files = depset(ctx.files.srcs)),
        AidlGenInfo(
            srcs = depset(srcs),
            hdrs = depset(hdrs),
            transitive_srcs = depset(
                direct = srcs + hdrs,
                transitive = transitive_srcs,
            ),
            transitive_include_dirs = depset(
                direct = [direct_include_dir],
                transitive = transitive_include_dirs,
                # construct with preorder so that direct_include_dir is
                # the first element returned from to_list()
                order = "preorder",
            ),
            flags = ctx.attr.flags,
        ),
    ]

aidl_library = rule(
    implementation = _aidl_library_rule_impl,
    attrs = {
        "srcs": attr.label_list(
            allow_files = [".aidl"],
            doc = "AIDL source files that contain StructuredParcelable" +
                  " AIDL defintions. These files can be compiled to language" +
                  " bindings.",
        ),
        "hdrs": attr.label_list(
            allow_files = [".aidl"],
            doc = "AIDL source files that contain UnstructuredParcelable" +
                  " AIDL defintions. These files cannot be compiled to language" +
                  " bindings, but can be referenced by other AIDL sources.",
        ),
        "deps": attr.label_list(
            providers = [AidlGenInfo],
            doc = "Targets listed here provide AIDL sources referenced" +
                  "by this library.",
        ),
        "include_dir": attr.string(
            doc = "Directory to add to include path of AIDL tool: " +
                  "passed to AIDL tool via -I flag. This should be " +
                  "provided relative to the package directory. ",
        ),
        "flags": attr.string_list(
            doc = "Flags to pass to AIDL tool",
        ),
    },
    provides = [AidlGenInfo],
)

def _generate_aidl_bindings(ctx, lang, aidl_info):
    """ Utility function for creating AIDL bindings from aidl_libraries.

    Args:
      ctx: context, used for declaring actions and new files and providing _aidl_tool
      lang: string, defines the language of the generated binding code
      aidl_src_infos: AidlGenInfo, list of sources to provide to AIDL compiler

    Returns:
        list of output files
    """

    #TODO(b/235113507) support C++ AIDL binding
    ext = ""
    if lang == "java":
        ext = ".java"
    else:
        fail("Cannot generate AIDL language bindings for `{}`.".format(lang))

    out_files = []
    for aidl_file in aidl_info.srcs.to_list():
        out_filename = paths.replace_extension(aidl_file.basename, ext)
        out_file = ctx.actions.declare_file(out_filename, sibling = aidl_file)
        out_files.append(out_file)

        args = ctx.actions.args()
        args.add_all(aidl_info.flags)
        args.add("--structured")
        args.add_all([
            "-I {}".format(i)
            for i in aidl_info.transitive_include_dirs.to_list()
        ])
        args.add(aidl_file.path)
        args.add(out_file)

        ctx.actions.run(
            inputs = aidl_info.transitive_srcs,
            outputs = [out_file],
            arguments = [args],
            progress_message = "Generating {} AIDL binding from {}".format(lang, aidl_file.short_path),
            executable = ctx.executable._aidl_tool,
        )

    return out_files

aidl_file_utils = struct(
    generate_aidl_bindings = _generate_aidl_bindings,
)
