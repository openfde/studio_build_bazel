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
        "local_include_dirs",
        "export_include_dirs",
        "flags",
    ],
)

def _aidl_library_rule_impl(ctx):
    transitive_srcs = []
    transitive_include_dirs = []

    aidl_import_infos = [d[AidlGenInfo] for d in ctx.attr.deps]
    for info in aidl_import_infos:
        transitive_srcs.append(info.transitive_srcs)
        transitive_include_dirs.append(info.export_include_dirs)

    local_include_dirs = depset(
       direct = [
           paths.join(ctx.label.package, i)
           for i in ctx.attr.local_include_dirs
       ],
    )

    if len(ctx.attr.export_include_dirs) == 0:
        direct_export_include_dirs = [ctx.label.package]
    else:
        direct_export_include_dirs = [
           paths.join(ctx.label.package, i)
           for i in ctx.attr.export_include_dirs
        ]
    export_include_dirs = depset(
       direct = direct_export_include_dirs,
       transitive = transitive_include_dirs,
    )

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
            local_include_dirs = local_include_dirs,
            export_include_dirs = export_include_dirs,
            flags = ctx.attr.flags,
        ),
    ]

aidl_library = rule(
    implementation = _aidl_library_rule_impl,
    attrs = {
        "srcs": attr.label_list(
            allow_files = [".aidl"],
        ),

        "hdrs": attr.label_list(
            allow_files = [".aidl"],
        ),

        "deps": attr.label_list(
            mandatory = False,
            providers = [AidlGenInfo],
            doc = "Targets listed here provide AIDL sources referenced"
                + "by this library."
        ),

        "local_include_dirs": attr.string_list(
            mandatory = False,
            doc = "Directories to add to include path of AIDL tool: "
                + "passed to AIDL tool via -I flag. These should be "
                + "provided relative to the package directory. "
                + "Non-transitive: will only be used to compile srcs "
                + "included in this target."
        ),

        "export_include_dirs": attr.string_list(
            mandatory = False,
            doc = "Directories to add to include path of AIDL tool:"
                + "passed to AIDL tool via -I flag. These should be"
                + "provided relative to the package directory."
                + "Transitive: these directories will be exported to "
                + "reverse dependencies."
        ),

        "flags": attr.string_list(
            mandatory = False,
            doc = "Flags to pass to AIDL tool"
        ),

        #TODO(b/233788150) remove once SDK dependencies are fixed
        # This attribute is only used to provide Java dependencies
        # that are usually provided via the sdk_version property
        # in Soong.
        "java_deps": attr.label_list(
            mandatory = False,
            providers = [JavaInfo],
            doc = "Dependencies to provide to Java compilation aspect"
        ),
    },
    provides = [AidlGenInfo],
)

def _generate_aidl_actions(
        ctx,
        lang,
        aidl_src_infos):
    """ Utility function for creating AIDL bindings from aidl_libraries.

    Args:
      ctx: context, used for declaring actions and new files and providing _aidl_tool
      lang: string, defines the language of the generated binding code
      aidl_src_infos: [AidlGenInfo], list of sources to provide to AIDL compiler

    Returns:
        list of output files
    """
    #TODO(b/235113507) support C++ AIDL binding
    ext = ""
    if lang == "java":
        ext = ".java"
    elif lang == "rust":
        ext = ".rs"
    else:
        fail("Cannot generate AIDL language bindings for `{}`.".format(lang))

    transitive_srcs = []
    include_dirs = []
    srcs = []
    flags = []
    for info in aidl_src_infos:
        srcs.extend(info.srcs.to_list())
        transitive_srcs.append(info.transitive_srcs)
        include_dirs.extend(info.export_include_dirs.to_list())
        include_dirs.extend(info.local_include_dirs.to_list())
        flags.extend(info.flags)

    inputs = depset(
        direct = srcs,
        transitive = transitive_srcs,
    )

    out_files = []
    for aidl_file in srcs:
        out_filename = paths.replace_extension(aidl_file.basename, ext)
        out_file = ctx.actions.declare_file(out_filename, sibling = aidl_file)
        out_files.append(out_file)

        args = ctx.actions.args()
        args.add_all(flags)
        args.add("--structured")
        args.add_all(["-I {}".format(i) for i in include_dirs])
        args.add(aidl_file.path)
        if lang != "java":
            args.add_all(["--lang", lang])
            args.add_all(["--out", out_file.dirname])
        else:
            # the AIDL tool ouputs Java code in a package directory structure
            # so we must use a different syntax for the command arguments to ensure
            # that the file is placed where we declared it
            args.add(out_file)

        ctx.actions.run(
            inputs = inputs,
            outputs = [out_file],
            arguments = [args],
            progress_message = "Generating {} AIDL binding from {}".format(lang, aidl_file.short_path),
            executable = ctx.executable._aidl_tool,
        )

    return out_files

aidl_file_utils = struct(
    generate_aidl_actions = _generate_aidl_actions,
)
