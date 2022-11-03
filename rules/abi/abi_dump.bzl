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

load("//build/bazel/platforms:platform_utils.bzl", "platforms")
load(
    "//build/bazel/rules/cc:cc_library_common.bzl",
    "build_compilation_flags",
    "get_non_header_srcs",
    "is_bionic_lib",
    "is_bootstrap_lib",
    "is_ndk_lib",
    "parse_apex_sdk_version",
)
load("//build/bazel/rules/cc:cc_library_static.bzl", "CcStaticLibraryInfo")
load("@soong_injection//product_config:product_variables.bzl", "product_vars")
load("@bazel_tools//tools/cpp:toolchain_utils.bzl", "find_cpp_toolchain")
load(
    "@bazel_tools//tools/build_defs/cc:action_names.bzl",
    "CPP_COMPILE_ACTION_NAME",
    "C_COMPILE_ACTION_NAME",
)
load("@bazel_skylib//lib:paths.bzl", "paths")
load("@bazel_skylib//rules:common_settings.bzl", "BuildSettingInfo")

AbiDumpInfo = provider(fields = ["dump_files"])
AbiDiffInfo = provider(fields = ["diff_files"])

def _abi_dump_aspect_impl(target, ctx):
    if not abi_diff_enabled(ctx, ctx.label.name):
        return [
            AbiDumpInfo(
                dump_files = depset(),
            ),
        ]

    transitive_dumps = []
    direct_dumps = []

    if CcStaticLibraryInfo in target:
        direct_dumps.extend(_create_abi_dumps(
            ctx,
            target,
            ctx.rule.files.srcs_cpp,
            ctx.rule.attr.copts_cpp,
            CPP_COMPILE_ACTION_NAME,
        ))
        direct_dumps.extend(_create_abi_dumps(
            ctx,
            target,
            ctx.rule.files.srcs_c,
            ctx.rule.attr.copts_c,
            C_COMPILE_ACTION_NAME,
        ))

        for dep in ctx.rule.attr.static_deps:
            if AbiDumpInfo in dep:
                transitive_dumps.append(dep[AbiDumpInfo].dump_files)

    return [
        AbiDumpInfo(
            dump_files = depset(
                direct_dumps,
                transitive = transitive_dumps,
            ),
        ),
    ]

abi_dump_aspect = aspect(
    implementation = _abi_dump_aspect_impl,
    attr_aspects = ["static_deps"],
    attrs = {
        "abi_checker_enabled": attr.bool(default = False),
        "abi_checker_explicitly_disabled": attr.bool(default = False),
        "has_stubs": attr.bool(default = False),
        "_skip_abi_checks": attr.label(
            default = "//build/bazel/flags/cc/abi:skip_abi_checks",
        ),
        "_in_apex": attr.label(
            default = "//build/bazel/rules/apex:in_apex",
        ),
        "_abi_dumper": attr.label(
            allow_files = True,
            executable = True,
            cfg = "exec",
            default = Label("//prebuilts/clang-tools:linux-x86/bin/header-abi-dumper"),
        ),
        "_platform_utils": attr.label(default = Label("//build/bazel/platforms:platform_utils")),
    },
    toolchains = ["@bazel_tools//tools/cpp:toolchain_type"],
    fragments = ["cpp"],
    provides = [AbiDumpInfo],
)

def _create_abi_dumps(ctx, target, srcs, user_flags, action_name):
    dumps = []

    if len(srcs) > 0:
        compilation_context, compilation_flags = build_compilation_flags(
            ctx,
            ctx.rule.attr.roots + ctx.rule.attr.deps + ctx.rule.attr.includes,
            user_flags,
            action_name,
        )
        sources, headers = get_non_header_srcs(srcs)

        header_inputs = (
            headers +
            compilation_context.headers.to_list() +
            compilation_context.direct_headers +
            compilation_context.direct_private_headers +
            compilation_context.direct_public_headers +
            compilation_context.direct_textual_headers
        )
        for file in sources:
            output = _create_abi_dump(ctx, target, file, header_inputs, compilation_context, compilation_flags)
            dumps.append(output)

    return dumps

def _create_abi_dump(ctx, target, src, header_inputs, compilation_context, compilation_flags):
    """ Utility function to generate abi dump file."""

    file = src.dirname + "/" + target.label.name + "." + src.basename + ".sdump"
    output = ctx.actions.declare_file(file)
    args = ctx.actions.args()

    args.add_all(["--root-dir", "."])
    args.add_all(["-o", output])
    args.add(src)

    for dir in ctx.rule.attr.export[CcInfo].compilation_context.includes.to_list():
        args.add_all(["-I", dir])
    for dir in ctx.rule.attr.export[CcInfo].compilation_context.system_includes.to_list():
        args.add_all(["-I", dir])

    args.add("--")
    args.add_all(compilation_flags)

    args.add("-w")

    # TODO: support darwin as well?
    args.add_all(["-isystem", "prebuilts/clang-tools/linux-x86/clang-headers"])

    ctx.actions.run(
        inputs = [src] + header_inputs,
        executable = ctx.executable._abi_dumper,
        outputs = [output],
        arguments = [args],
        execution_requirements = {
            "no-sandbox": "1",
        },
        mnemonic = "AbiDump",
    )

    return output

def create_linked_abi_dump(ctx, dump_files):
    """ Utility function to generate abi dump files."""
    shared_files = ctx.attr.shared[DefaultInfo].files.to_list()
    if len(shared_files) != 1:
        fail("Expected only one shared library file")

    file = ctx.attr.soname + ".lsdump"
    output = ctx.actions.declare_file(file)
    args = ctx.actions.args()

    args.add_all(["--root-dir", "."])
    args.add_all(["-o", output])
    args.add_all(["-so", shared_files[0]])
    inputs = dump_files + [shared_files[0]]

    if ctx.file.abi_checker_symbol_file != None:
        args.add_all(["-v", ctx.file.abi_checker_symbol_file.path])
        inputs.append(ctx.file.abi_checker_symbol_file)
    for v in ctx.attr.abi_checker_exclude_symbol_versions:
        args.add_all(["--exclude-symbol-version", v])
    for t in ctx.attr.abi_checker_exclude_symbol_tags:
        args.add_all(["--exclude-symbol-tag", t])

    args.add_all(["-arch", platforms.get_target_arch(ctx.attr._platform_utils)])

    for dir in ctx.attr.root[CcInfo].compilation_context.includes.to_list():
        args.add_all(["-I", dir])
    for dir in ctx.attr.root[CcInfo].compilation_context.system_includes.to_list():
        args.add_all(["-I", dir])

    args.add_all([d.path for d in dump_files])

    ctx.actions.run(
        inputs = inputs,
        executable = ctx.executable._abi_linker,
        outputs = [output],
        arguments = [args],
        execution_requirements = {
            "no-sandbox": "1",
        },
        mnemonic = "AbiLink",
    )

    return output

def create_abi_diff(ctx, dump_file):
    sdk_version = str(product_vars["Platform_sdk_version"])
    pre_version = int(parse_apex_sdk_version(sdk_version))
    version = "current"

    arch = platforms.get_target_arch(ctx.attr._platform_utils)
    bitness = platforms.get_target_bitness(ctx.attr._platform_utils)
    abi_class = "platform"
    if is_ndk_lib(ctx.label.name):
        abi_class = "ndk"

    # The logic below comes from linkSAbiDumpFiles in cc/library.go
    ref_found = None
    if product_vars["Platform_sdk_final"] == "true":
        version = sdk_version
        pre_version -= 1
    else:
        ref_found = _find_abi_ref_file(ctx, pre_version, arch, bitness, abi_class, dump_file.basename)
        if ref_found == None:
            pre_version -= 1

    # TODO: it could be lsdump.gz file if lsdump doesn't exist, no lsdump.gz exists currently though.

    diff_files = []
    if ref_found == None:
        ref_found = _find_abi_ref_file(ctx, pre_version, arch, bitness, abi_class, dump_file.basename)
    if ref_found != None:
        diff_files.append(_run_abi_diff(ctx, arch, pre_version, dump_file, ref_found, True))

    ref_found = _find_abi_ref_file(ctx, version, arch, bitness, abi_class, dump_file.basename)
    if ref_found != None:
        diff_files.append(_run_abi_diff(ctx, arch, version, dump_file, ref_found, False))

    return diff_files

def _run_abi_diff(ctx, arch, version, dump_file, ref_found, pre_version_diff):
    lib_name = ctx.attr.soname.removesuffix(".so")

    args = ctx.actions.args()

    if ctx.attr.abi_checker_check_all_apis:
        args.add("-check-all-apis")
    else:
        args.add_all(["-allow-unreferenced-changes", "-allow-unreferenced-elf-symbol-changes"])

    if pre_version_diff:
        args.add_all(["-target-version", version + 1])
        diff_file_name = ctx.attr.soname + "." + str(version) + ".abidiff"
    else:
        args.add_all(["-target-version", "current"])
        diff_file_name = ctx.attr.soname + ".abidiff"

    args.add("-allow-extensions")
    if is_ndk_lib(ctx.label.name):
        args.add("-consider-opaque-types-different")

    if len(ctx.attr.abi_checker_diff_flags) > 0:
        args.add_all(ctx.attr.abi_checker_diff_flags)

    args.add_all(["-lib", lib_name])
    args.add_all(["-arch", arch])

    diff_file = ctx.actions.declare_file(diff_file_name)
    args.add_all(["-o", diff_file])
    args.add_all(["-new", dump_file])
    args.add_all(["-old", ref_found])

    ctx.actions.run(
        inputs = [dump_file, ref_found],
        executable = ctx.executable._abi_diff,
        outputs = [diff_file],
        arguments = [args],
        mnemonic = "AbiDiff",
    )

    return diff_file

def _find_abi_ref_file(ctx, version, arch, bitness, abi_class, lsdump_name):
    if abi_class == "platform":
        abi_ref_dumps = ctx.attr.abi_ref_dumps_platform
    elif abi_class == "ndk":
        abi_ref_dumps = ctx.attr.abi_ref_dumps_ndk
    else:
        fail("Unsupported ABI class: %s" % abi_class)

    ref_dump_file = paths.join(
        ctx.attr.ref_dumps_home,
        abi_class,
        str(version),
        str(bitness),
        arch,
        "source-based",
        lsdump_name,
    )

    ref_file = None

    for file in abi_ref_dumps.files.to_list():
        if ref_dump_file == file.path:
            ref_file = file
            break

    return ref_file

def abi_diff_enabled(ctx, lib_name):
    # The logic here is based on the shouldCreateSourceAbiDumpForLibrary() in sabi.go

    if ctx.attr._skip_abi_checks[BuildSettingInfo].value:
        return False
    if not platforms.is_target_android(ctx.attr._platform_utils):
        return False
    if ctx.coverage_instrumented():
        return False
    if ctx.attr._in_apex[BuildSettingInfo].value:
        if not ctx.attr.has_stubs:
            return False
    elif is_bionic_lib(lib_name) or is_bootstrap_lib(lib_name):
        return False
    if ctx.attr.abi_checker_explicitly_disabled:
        return False
    if ctx.attr.abi_checker_enabled or ctx.attr.has_stubs:
        return True
    if is_ndk_lib(lib_name):
        return True

    # TODO: handle all the other checks in sabi.go
    return False

def _abi_dump_impl(ctx):
    diff_files = None
    if abi_diff_enabled(ctx, ctx.attr.soname.removesuffix(".so")):
        dump_files = ctx.attr.root[AbiDumpInfo].dump_files.to_list()
        linked_dump_file = create_linked_abi_dump(ctx, dump_files)
        diff_files = create_abi_diff(ctx, linked_dump_file)

    return ([
        AbiDiffInfo(diff_files = diff_files),
        #OutputGroupInfo(_validation = depset([diff_file])),
    ])

abi_dump = rule(
    implementation = _abi_dump_impl,
    attrs = {
        "shared": attr.label(mandatory = True, providers = [CcSharedLibraryInfo]),
        "root": attr.label(mandatory = True, providers = [CcInfo], aspects = [abi_dump_aspect]),
        "soname": attr.string(mandatory = True),
        "has_stubs": attr.bool(default = False),
        "abi_checker_enabled": attr.bool(default = False),
        "abi_checker_explicitly_disabled": attr.bool(default = False),
        "abi_checker_symbol_file": attr.label(allow_single_file = True),
        "abi_checker_exclude_symbol_versions": attr.string_list(default = []),
        "abi_checker_exclude_symbol_tags": attr.string_list(default = []),
        "abi_checker_check_all_apis": attr.bool(default = False),
        "abi_checker_diff_flags": attr.string_list(default = []),
        "abi_ref_dumps_platform": attr.label(default = "//prebuilts/abi-dumps/platform:bp2build_all_srcs"),
        "abi_ref_dumps_ndk": attr.label(default = "//prebuilts/abi-dumps/ndk:bp2build_all_srcs"),
        "ref_dumps_home": attr.string(default = "prebuilts/abi-dumps"),
        "_skip_abi_checks": attr.label(
            default = "//build/bazel/flags/cc/abi:skip_abi_checks",
        ),
        "_in_apex": attr.label(
            default = "//build/bazel/rules/apex:in_apex",
        ),
        "_abi_dumper": attr.label(
            allow_files = True,
            executable = True,
            cfg = "exec",
            default = Label("//prebuilts/clang-tools:linux-x86/bin/header-abi-dumper"),
        ),
        "_abi_linker": attr.label(
            allow_files = True,
            executable = True,
            cfg = "exec",
            default = Label("//prebuilts/clang-tools:linux-x86/bin/header-abi-linker"),
        ),
        "_abi_diff": attr.label(
            allow_files = True,
            executable = True,
            cfg = "exec",
            default = Label("//prebuilts/clang-tools:linux-x86/bin/header-abi-diff"),
        ),
        "_platform_utils": attr.label(default = Label("//build/bazel/platforms:platform_utils")),
    },
    fragments = ["cpp"],
    toolchains = ["@bazel_tools//tools/cpp:toolchain_type"],
)
