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
load(":library.bzl", "py_library")
load("@bazel_skylib//lib:paths.bzl", "paths")

def _get_real_short_path(file):
    # For some reason, files from other archives have short paths that look like:
    #   ../com_google_protobuf/google/protobuf/descriptor.proto
    short_path = file.short_path
    if short_path.startswith("../"):
        second_slash = short_path.index("/", 3)
        short_path = short_path[second_slash + 1:]

    # Sometimes it has another few prefixes like:
    #   _virtual_imports/any_proto/google/protobuf/any.proto
    #   benchmarks/_virtual_imports/100_msgs_proto/benchmarks/100_msgs.proto
    # We want just google/protobuf/any.proto.
    virtual_imports = "_virtual_imports/"
    if virtual_imports in short_path:
        short_path = short_path.split(virtual_imports)[1].split("/", 1)[1]
    return short_path

def _file_to_proto_include(f):
    return "-I{0}={1}".format(_get_real_short_path(f), f.path)

def _file_to_path(f):
    return f.path

def _py_proto_sources_gen_rule_impl(ctx):
    all_outputs = []
    for dep in ctx.attr.deps:
        proto_info = dep[ProtoInfo]

        outputs = []
        protoc_out_folder = "" #ctx.label.name + "_proto_gen_dir"
        for name in proto_info.direct_sources:
            # prefix with label.name to prevent collisions between targets
            # if proto compliation becomes an aspect, can prefix with output
            # information instead to allow reuse, e.g. multiple cc `lite`
            # libraries containing the same proto file
            out_name = paths.split_extension(_get_real_short_path(name))[0] + "_pb2.py"
            for include_dir in ctx.attr.local_include_dirs:
                if not include_dir.endswith('/'):
                    include_dir += '/'
                if out_name.startswith(include_dir):
                    out_name = out_name[len(include_dir):]
            out_name = paths.join(protoc_out_folder, out_name)
            outputs.append(ctx.actions.declare_file(out_name))
            print(outputs[-1].path)

        print("--python_out="+paths.join(ctx.bin_dir.path, ctx.label.package, protoc_out_folder))
        print("outputs[-1].root: "+outputs[-1].root.path)

        args = ctx.actions.args()
        args.add("--python_out="+paths.join(ctx.bin_dir.path, ctx.label.package, protoc_out_folder))
        args.add_all(["-I"+paths.join(proto_info.proto_source_root, include_dir) for include_dir in ctx.attr.local_include_dirs])
        args.add_all(["-I", proto_info.proto_source_root])
        #args.add_all(proto_info.transitive_imports, map_each = _file_to_proto_include)
        args.add_all(proto_info.direct_sources, map_each = _file_to_path)

        # args = [
        #     "--python_out="+paths.join(ctx.bin_dir.path, ctx.label.package, protoc_out_folder),
        # ] + [
        #     "-I"+paths.join(proto_info.proto_source_root, include_dir) for include_dir in ctx.attr.local_include_dirs
        # ] + [
        #     f.path for f in proto_info.direct_sources
        # ]

        ctx.actions.run(
            inputs = depset(
                direct = proto_info.direct_sources,
                transitive = [proto_info.transitive_imports],
            ),
            executable = ctx.executable._protoc,
            outputs = outputs,
            arguments = [args],
            mnemonic = "PyProtoGen",
        )

        all_outputs.extend(outputs)

    output_depset = depset(direct = all_outputs)
    return [
        DefaultInfo(files = output_depset),
        PyInfo(transitive_sources = output_depset, imports = depset(direct = [paths.join("__main__", ctx.label.package, protoc_out_folder)]))
    ]

_py_proto_sources_gen = rule(
    implementation = _py_proto_sources_gen_rule_impl,
    attrs = {
        "deps": attr.label_list(
            providers = [ProtoInfo],
            doc = "proto_library or any other target exposing ProtoInfo provider with *.proto files",
            mandatory = True,
        ),
        "local_include_dirs": attr.string_list(
            doc = "Include dirs relative to the current package. They get added as -I flags to protoc",
        ),
        "_protoc": attr.label(
            default = Label("//external/protobuf:aprotoc"),
            executable = True,
            cfg = "exec",
        ),
    },
)

def py_proto_library(
        name,
        deps = [],
        local_include_dirs = [],
        target_compatible_with = []):
    proto_lib_name = name + "_proto_gen"

    _py_proto_sources_gen(
        name = proto_lib_name,
        local_include_dirs = local_include_dirs,
        deps = deps,
    )

    # There may be a better way to do this, but proto_lib_name appears in both srcs
    # and deps because it must appear in srcs to cause the protobuf files to
    # actually be compiled, and it must appear in deps for the PyInfo provider to
    # be respected and the "imports" path to be included in this library.
    py_library(
        name = name,
        srcs = [":"+proto_lib_name],
        deps = [":"+proto_lib_name] + (["//external/protobuf:libprotobuf-python"] if "libprotobuf-python" not in name else []),
        target_compatible_with = target_compatible_with,
    )
