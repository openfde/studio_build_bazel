"""
Copyright (C) 2022 The Android Open Source Project

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under thes License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
"""

load("//build/bazel/rules/aidl:library.bzl", "AidlGenInfo")
load("@bazel_skylib//lib:paths.bzl", "paths")
load(":cc_library_common.bzl", "create_ccinfo_for_includes")
load("//build/bazel/rules/cc:cc_library_static.bzl", "cc_library_static")

_SOURCES = "sources"
_HEADERS = "headers"
_OUT_DIR = "outdir"

def cc_aidl_library(name, deps, target_compatible_with = []):
    """
    Generate AIDL stub code for C++ and wrap it in a cc_library_static target

    Args:
        name:           (String) name of the cc_library_static target
        deps:           (list[AidlGenInfo]) list of all aidl_libraries that this
                        this cc_aidl_library depends on
        deps:
        target_compatible_with:
    """
    aidl_code_gen = name + "_aidl_code_gen"
    cc_aidl_code_gen(
        name = aidl_code_gen,
        deps = deps,
    )
    cc_library_static(
        name = name,
        srcs = [":" + aidl_code_gen],
        deps = [
            aidl_code_gen,
            "//frameworks/native/libs/binder:libbinder_headers",
            "//system/core/libutils:libutils",
        ],
        target_compatible_with = target_compatible_with,
    )

def _cc_aidl_code_gen_impl(ctx):
    """
    Generate stub C++ code from direct aidl srcs using transitive deps

    Args:
        ctx: (RuleContext)
    Returns:
        (DefaultInfo) Generated .cpp and .cpp.d files
        (CcInfo)      Generated headers and their include dirs
    """
    generated_srcs, generated_hdrs, include_dirs = [], [], []

    for aidl_info in [d[AidlGenInfo] for d in ctx.attr.deps]:
        stub = _generate_aidl_action(ctx, aidl_info)
        generated_srcs.extend(stub[_SOURCES])
        generated_hdrs.extend(stub[_HEADERS])
        include_dirs.extend([stub[_OUT_DIR]])

    return [
        DefaultInfo(files = depset(direct = generated_srcs + generated_hdrs)),
        create_ccinfo_for_includes(
            ctx,
            hdrs = generated_hdrs,
            absolute_includes = include_dirs,
        ),
    ]

cc_aidl_code_gen = rule(
    implementation = _cc_aidl_code_gen_impl,
    attrs = {
        "deps": attr.label_list(
            providers = [AidlGenInfo],
            # aspects = [aidl_aspect],
        ),
        "_aidl": attr.label(
            allow_single_file = True,
            executable = True,
            cfg = "exec",
            default = Label("//prebuilts/build-tools:linux-x86/bin/aidl"),
        ),
    },
    provides = [CcInfo],
)

def _declare_stub_files(ctx, aidl_file):
    """
    Declare stub files that AIDL compiles to for cc

    Args:
      ctx:        (Context) Used to register declare_file actions.
      aidl_file:  (File) The aidl file
    Returns:
      (list[File]) List of declared stub files
    """

    short_basename = paths.replace_extension(aidl_file.basename, "")
    header_basename = short_basename + ".h"
    cpp_basename = short_basename + ".cpp"

    # Strip prefix I before creating basenames for bp and bn headers
    if short_basename.startswith("I"):
        short_basename = short_basename.removeprefix("I")
    bp_header_basename = "Bp" + short_basename + ".h"
    bn_header_basename = "Bn" + short_basename + ".h"

    basenames = [
        header_basename,
        cpp_basename,
        bp_header_basename,
        bn_header_basename,
    ]

    outputs = []

    for basename in basenames:
        file = ctx.actions.declare_file(
            basename,
            sibling = aidl_file,
        )
        outputs.append(file)

    return outputs

def _generate_aidl_action(ctx, aidl_info):
    """
    Compiling AIDL Binding

    Args:
      ctx:        (Context) Used to register declare_file actions.
      aidl_info:  (AidlGenInfo) Info returned from aidl_library target
    Returns:
      (Dict)      A dict of generated files and out dir
    """

    ret = {}
    ret[_SOURCES], ret[_HEADERS] = [], []

    # transitive_include_dirs is traversed in preorder
    direct_include_dir = aidl_info.transitive_include_dirs.to_list()[0]
    ret[_OUT_DIR] = ctx.genfiles_dir.path + "/" + direct_include_dir

    for aidl_file in aidl_info.srcs.to_list():
        depfile_basename = paths.replace_extension(aidl_file.basename, "") + ".cpp.d"
        depfile = ctx.actions.declare_file(
            depfile_basename,
            sibling = aidl_file,
        )
        outputs = _declare_stub_files(ctx, aidl_file)
        outputs.append(depfile)

        for file in outputs:
            if file.basename.endswith(".h"):
                ret[_HEADERS].append(file)
            if file.basename.endswith(".cpp") or file.basename.endswith(".cpp.d"):
                ret[_SOURCES].append(file)
            if file.basename.endswith(".cpp.d"):
                depfile = file

        args = ctx.actions.args()

        args.add_all([
            "--ninja",
            "--lang=cpp",
            "--dep={}".format(depfile.path),
            "--out={}".format(ret[_OUT_DIR]),
            "--header_out={}".format(ret[_OUT_DIR]),
        ])
        args.add_all(["-I {}".format(i) for i in aidl_info.transitive_include_dirs.to_list()])
        args.add(aidl_file.path)

        ctx.actions.run(
            inputs = aidl_info.transitive_srcs,
            outputs = outputs,
            executable = ctx.executable._aidl,
            arguments = [args],
            progress_message = "Compiling AIDL binding from {}".format(aidl_file.short_path),
        )

    return ret
