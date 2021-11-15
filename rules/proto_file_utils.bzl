"""
Copyright (C) 2021 The Android Open Source Project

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

def _generate_and_declare_output_files(
        ctx,
        file_names,
        type_dictionary):
    ret = {}
    for typ in type_dictionary:
        ret[typ] = []

    for name in file_names:
        short_path = name.short_path
        for typ, ext in type_dictionary.items():
            out_name = paths.replace_extension(short_path, ext)
            declared = ctx.actions.declare_file(out_name)
            ret[typ].append(declared)

    return ret

def _generate_proto_action(
        proto_info,
        protoc,
        ctx,
        type_dictionary,
        out_flags,
        plugin_executable = None,
        out_arg = None,
        mnemonic = "ProtoGen"):
    """ Utility function for creating proto_compiler action.

    Args:
      proto_info: ProtoInfo
      protoc: proto compiler executable.
      actions: used for declaring action.
      ctx: context, used for declaring new files only.
      plugin_executable: plugin executable file
      out_arg: as appropriate., if plugin_executable and out_arg are both supplied, plugin_executable is preferred

    Returns:
      Dictionary with declared files grouped by type.
    """
    proto_srcs = proto_info.direct_sources

    outs = proto_file_utils.generate_and_declare_output_files(
        ctx,
        proto_srcs,
        type_dictionary,
    )

    dir_out = ctx.genfiles_dir.path + "/" + ctx.attr.name

    transitive_proto_srcs = proto_info.transitive_imports

    tools = [protoc]
    dir_out = ctx.genfiles_dir.path + "/" + ctx.label.package
    args = []
    args.append(protoc.path)
    if plugin_executable:
        tools.append(plugin_executable)
        args.append("--plugin=protoc-gen-PLUGIN=" + plugin_executable.path)
        args.append("--PLUGIN_out=" + ",".join(out_flags) + ":" + dir_out)
    else:
        args.append("{}={}:{}".format(out_arg, ",".join(out_flags), dir_out))

    args.extend(["-I", proto_info.proto_source_root])
    args.extend(["-I{0}={1}".format(f.short_path, f.path) for f in transitive_proto_srcs.to_list()])
    args.extend([f.short_path for f in proto_srcs])

    inputs = depset(
        direct = proto_srcs,
        transitive = [transitive_proto_srcs],
    )

    outputs = []
    for out_files in outs.values():
        outputs.extend(out_files)

    ctx.actions.run_shell(
        inputs = inputs,
        tools = tools,
        outputs = outputs,
        command = " ".join(args),
        mnemonic = mnemonic,
    )
    return outs

proto_file_utils = struct(
    generate_and_declare_output_files = _generate_and_declare_output_files,
    generate_proto_action = _generate_proto_action,
)
