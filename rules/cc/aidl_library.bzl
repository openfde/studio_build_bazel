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
load(":cc_library_common.bzl", "create_ccinfo_for_includes", "get_includes_paths")

_SOURCES_KEY = "sources"
_HEADERS_KEY = "headers"

def _cc_aidl_library_rule_impl(ctx):
    aidl_infos = [d[AidlGenInfo] for d in ctx.attr.deps]

    # print(aidl_infos)
    srcs, hdrs, includes = [], [], []
    for aidl_info in aidl_infos:
        outs = _generate_aidl_bindings(
            ctx,
            aidl_info,
        )
        srcs.extend(outs[_SOURCES_KEY])
        hdrs.extend(outs[_HEADERS_KEY])
        includes.extend(aidl_info.transitive_include_dirs.to_list())

    # print("include", get_includes_paths(ctx, dirs = includes, package_relative = False))

    # print(hdrs)

    return (
        DefaultInfo(files = depset(direct = srcs + hdrs)),
        create_ccinfo_for_includes(ctx, hdrs = hdrs, absolute_includes = includes),
    )

# Generate CC AIDL Binding. Return a dict of srcs and hdrs
def _generate_aidl_bindings(ctx, aidl_info):
    ret = {}
    ret[_HEADERS_KEY] = []
    ret[_SOURCES_KEY] = []

    # transitive_include_dirs is traversed in preorder
    direct_include_dir = aidl_info.transitive_include_dirs.to_list()[0]
    gen_dir = ctx.var["GENDIR"]

    for aidl_file in aidl_info.srcs.to_list():
        # aidl_file.transitive_include_dirs.direct gives the package path
        short_basename = paths.replace_extension(aidl_file.basename, "")

        header_basename = short_basename + ".h"
        cpp_basename = short_basename + ".cpp"
        dep_basename = short_basename + ".cpp.d"
        dep_file = ctx.actions.declare_file(dep_basename, sibling = aidl_file)

        if short_basename.startswith("I"):
            short_basename = short_basename.removeprefix("I")
        bp_header_basename = "Bp" + short_basename + ".h"
        bn_header_basename = "Bn" + short_basename + ".h"

        outputs = [dep_file]
        for n in [header_basename, cpp_basename, bp_header_basename, bn_header_basename]:
            file = ctx.actions.declare_file(n, sibling = aidl_file)
            if n.endswith(".h"):
                ret[_HEADERS_KEY].append(file)
            if n.endswith(".cpp"):
                ret[_SOURCES_KEY].append(file)
            outputs.append(file)

        args = ctx.actions.args()
        args.add("--ninja")
        args.add("--lang=cpp")
        args.add("--dep={}".format(dep_file.path))

        # TODO: should we just need to include the direct include dir?
        args.add_all(["-I {}".format(i) for i in aidl_info.transitive_include_dirs.to_list()])
        out_dir = gen_dir + "/" + direct_include_dir
        args.add_all([
            "--out={}".format(out_dir),
            "--header_out={}".format(out_dir),
        ])
        args.add(aidl_file.path)

        ctx.actions.run(
            inputs = aidl_info.transitive_srcs,
            outputs = outputs,
            executable = ctx.executable._aidl,
            arguments = [args],
            progress_message = "Generating cc AIDL binding from {}".format(aidl_file.short_path),
        )

    return ret

cc_aidl_library = rule(
    implementation = _cc_aidl_library_rule_impl,
    attrs = {
        "deps": attr.label_list(
            providers = [AidlGenInfo],
            # aspect = []
        ),
        "_aidl": attr.label(
            allow_files = True,
            executable = True,
            cfg = "exec",
            default = Label("//prebuilts/build-tools:linux-x86/bin/aidl"),
        ),
    },
    provides = [CcInfo],
)
