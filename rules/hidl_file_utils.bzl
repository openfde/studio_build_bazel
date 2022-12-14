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
LANGUAGE_JAVA = "java"
LANGUAGE_JAVA_CONSTANTS = "java-constants"
INTERFACE_HEADER_PREFIXES = ["I", "Bs", "BnHw", "BpHw", "IHw"]
TYPE_HEADER_PREFIXES = ["", "hw"]
JAVA_SUFFIX = "-java_gen_java/gen"

def _generate_hidl_action(
        hidl_info,
        language,
        ctx):
    """ Utility function for generating code for the given language from HIDL interface."""

    hidl_srcs = hidl_info.srcs.to_list()
    inputs = depset(
        direct = hidl_srcs,
        # These are needed for hidl-gen to correctly generate the code.
        transitive = [hidl_info.transitive_srcs, hidl_info.transitive_root_interface_files],
    )

    outputs = _generate_and_declare_output_files(
        ctx,
        hidl_info.fq_name,
        language,
        hidl_srcs,
    )

    args = ctx.actions.args()

    args.add("-R")
    args.add_all(["-p", "."])
    args.add_all(["-L", language])
    for root in hidl_info.transitive_roots.to_list():
        args.add_all(["-r", root])
    args.add(hidl_info.fq_name)

    # Java output is a folder, its output path has to be added to args
    # after declaration.
    if language == LANGUAGE_JAVA:
        args.add_all(["-o", outputs[0].path])
    else:
        output_dir = paths.join(ctx.bin_dir.path, ctx.label.package)
        args.add_all(["-o", output_dir])

    ctx.actions.run(
        inputs = inputs,
        executable = ctx.executable._hidl_gen,
        outputs = outputs,
        arguments = [args],
        mnemonic = "HidlGen" + _get_language_string(language),
    )

    # Java has one more step here: using soong_zip to add the output of
    # hidl-gen into srcs.srcjar
    if language == LANGUAGE_JAVA:
        args = ctx.actions.args()
        java_output = [ctx.actions.declare_file("srcs.srcjar")]
        args.add_all(["-o", java_output[0].path])
        args.add_all(["-C", outputs[0].path])
        args.add_all(["-D", outputs[0].path])
        ctx.actions.run(
            inputs = outputs,
            executable = ctx.executable._soong_zip,
            outputs = java_output,
            arguments = [args],
            mnemonic = "SoongZip" + _get_language_string(language),
        )
        return java_output

    return outputs

def _get_language_string(language):
    if language == LANGUAGE_CC_HEADERS:
        return "CcHeader"
    elif language == LANGUAGE_CC_SOURCES:
        return "Cc"
    elif language == LANGUAGE_JAVA:
        return "Java"

def _generate_and_declare_output_files(
        ctx,
        fq_name,
        language,
        hidl_srcs):
    files = []

    # Break FQ name such as android.hardware.neuralnetworks@1.3 into
    # android/hardware/neuralnetworks/1.3
    # (or android/hardware/neuralnetworks/V1_3 for java constants)
    # which is the directory structure that hidl-gen uses to generate files.
    parts = fq_name.split("@")
    dirname = paths.join(parts[0].replace(".", "/"), parts[1])

    for src in hidl_srcs:
        filename = src.basename

        # "I" prefix indicates that this file is a interface file, the rest are
        # files that define types. Interface files and type files are treated
        # differently when generating code using hidl-gen.
        basename = filename.removeprefix("I").removesuffix(".hal")
        interface = _is_interface(filename)
        if language == LANGUAGE_CC_HEADERS:
            if interface:
                prefixes = INTERFACE_HEADER_PREFIXES
            else:
                prefixes = TYPE_HEADER_PREFIXES
            for prefix in prefixes:
                out_name = paths.join(dirname, prefix + basename + ".h")
                declared = ctx.actions.declare_file(out_name)
                files.append(declared)
        elif language == LANGUAGE_CC_SOURCES:
            if interface:
                out_name = paths.join(dirname, basename + "All.cpp")
            else:
                out_name = paths.join(dirname, basename + ".cpp")
            declared = ctx.actions.declare_file(out_name)
            files.append(declared)
        elif language == LANGUAGE_JAVA:
            declared = ctx.actions.declare_directory("src")
            files.append(declared)

    return files

def _is_interface(filename):
    if not filename.endswith(".hal"):
        fail("HIDL source file must be a .hal file: %s" % filename)

    return filename.startswith("I")

hidl_file_utils = struct(
    generate_hidl_action = _generate_hidl_action,
)
