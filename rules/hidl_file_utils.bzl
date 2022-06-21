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

load("//build/bazel/rules/hidl:hidl_library.bzl", "HidlInfo")
load("@bazel_skylib//lib:paths.bzl", "paths")

LANGUAGE_CC_HEADERS = "c++-headers"
LANGUAGE_CC_SOURCES = "c++-sources"

def _generate_hidl_action(
        hidl_info,
        language,
        ctx,
        mnemonic = "HidlGen"):
    """ Utility function for generating code for the given language from HIDL interface."""

    root_interfaces = []
    for root_interface in hidl_info.transitive_root_interfaces.to_list():
        root_interfaces.append(root_interface.files.to_list()[0])

    output_dir = paths.join(ctx.bin_dir.path, ctx.label.package, ctx.label.name)

    args = ctx.actions.args()

    args.add_all(["-o", output_dir])
    args.add_all(["-L", language])
    for root in hidl_info.transitive_roots.to_list():
        args.add_all(["-r", root])

    args.add(hidl_info.fq_name)

    hidl_srcs = hidl_info.srcs.to_list()
    inputs = depset(
        direct = hidl_srcs + hidl_info.transitive_srcs.to_list() + root_interfaces,
    )

    outputs = _generate_and_declare_output_files(
        ctx,
        language,
        hidl_srcs,
    )
    print("FFFFFFFF: ", output_dir)
    ctx.actions.run(
        inputs = inputs,
        executable = ctx.executable._hidl_gen,
        outputs = outputs,
        arguments = [args],
        mnemonic = mnemonic,
    )
    return outputs

def _generate_and_declare_output_files(
        ctx,
        language,
        hidl_srcs):
    files = []

    for src in hidl_srcs:
        short_path = src.short_path
        basename = src.basename
        dirname = src.dirname
        interface, type = _process_srcs(basename)
        if language == LANGUAGE_CC_HEADERS:
            if interface:
                interface_name = basename.strip("I").rstrip(".hal")
                for prefix in ["I", "Bs", "BnHw", "BpHw", "IHw"]:
                    out_name = paths.join(ctx.label.name, dirname, prefix + interface_name + ".h")
                    declared = ctx.actions.declare_file(out_name)
                    files.append(declared)
            elif type:
                type_name = basename.rstrip(".hal")
                for prefix in ["", "hw"]:
                    out_name = paths.join(ctx.label.name, dirname, prefix + type_name + ".h")
                    declared = ctx.actions.declare_file(out_name)
                    files.append(declared)
        elif language == LANGUAGE_CC_SOURCES:
            if interface:
                interface_name = basename.strip("I").rstrip(".hal")
                out_name = paths.join(ctx.label.name, dirname, interface_name + "All.cpp")
                declared = ctx.actions.declare_file(out_name)
                files.append(declared)
            elif type:
                type_name = basename.rstrip(".hal")
                out_name = paths.join(ctx.label.name, dirname, type_name + ".cpp")
                declared = ctx.actions.declare_file(out_name)
                files.append(declared)

    print("EEEEEEEE: ", files)
    return files

def _process_srcs(filename):
    interface = False
    type = False

    if not filename.endswith(".hal"):
        fail("HIDL source file must be a .hal file: %s" % filename)

    if filename.startswith("I"):
        interface = True
    else:
        type = True

    return interface, type

hidl_file_utils = struct(
    generate_hidl_action = _generate_hidl_action,
)