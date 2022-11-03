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
load("@bazel_skylib//lib:sets.bzl", "sets")
load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load(":abi_dump.bzl", "abi_dump")
load("//build/bazel/platforms:platform_utils.bzl", "platforms")
load("//build/bazel/rules/cc:cc_library_static.bzl", "cc_library_static")
load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")
load("//build/bazel/rules/cc:cc_library_common.bzl", "parse_apex_sdk_version")
load("//build/bazel/rules/test_common:rules.bzl", "expect_failure_test")
load("//build/bazel/rules/test_common:args.bzl", "get_arg_value", "get_arg_values")
load("@soong_injection//product_config:product_variables.bzl", "product_vars")

ABI_LINKER = "prebuilts/clang-tools/linux-x86/bin/header-abi-linker"
ABI_DIFF = "prebuilts/clang-tools/linux-x86/bin/header-abi-diff"
CXA_DEMANGLE = "external/libcxxabi/external/libcxxabi/src/libc++demangle.cxa_demangle.cpp.sdump"
REF_DUMPS_HOME = "build/bazel/rules/abi/abi-dumps"
ARCH = "x86_64"
BITNESS = 64
CONFIG_SETTING = {
    "//command_line_option:platforms": "@//build/bazel/platforms:android_x86_64",
}

def _abi_linker_action_test_impl(ctx):
    env = analysistest.begin(ctx)
    bin_home = analysistest.target_bin_dir_path(env)
    bazel_out_base = paths.join(bin_home, ctx.label.package)

    actions = analysistest.target_actions(env)
    link_actions = [a for a in actions if a.mnemonic == "AbiLink"]

    asserts.true(
        env,
        len(link_actions) == 1,
        "Abi link action not found: %s" % link_actions,
    )

    action = link_actions[0]

    stripped_so = paths.join(bazel_out_base, "lib" + ctx.attr.lib_name + "_stripped.so")
    symbol_file = paths.join(ctx.label.package, ctx.attr.symbol_file)
    asserts.set_equals(
        env,
        expected = sets.make(
            [paths.join(bazel_out_base, ctx.label.package, file + ".sdump") for file in ctx.attr.dumps] + [
                ABI_LINKER,
                paths.join(bin_home, CXA_DEMANGLE),
                stripped_so,
                symbol_file,
            ],
        ),
        actual = sets.make([
            file.path
            for file in action.inputs.to_list()
        ]),
    )

    lsdump_file = paths.join(bazel_out_base, ctx.attr.lib_name + ".so.lsdump")
    asserts.set_equals(
        env,
        expected = sets.make([lsdump_file]),
        actual = sets.make([
            file.path
            for file in action.outputs.to_list()
        ]),
    )

    argv = action.argv
    _test_arg_set_correctly(env, argv, "--root-dir", ".")
    _test_arg_set_correctly(env, argv, "-o", lsdump_file)
    _test_arg_set_correctly(env, argv, "-so", stripped_so)
    _test_arg_set_correctly(env, argv, "-arch", ARCH)
    _test_arg_set_correctly(env, argv, "-v", symbol_file)
    _test_arg_set_multi_values_correctly(env, argv, "--exclude-symbol-version", ctx.attr.exclude_symbol_versions)
    _test_arg_set_multi_values_correctly(env, argv, "--exclude-symbol-tag", ctx.attr.exclude_symbol_tags)
    _test_arg_set_multi_values_correctly(
        env,
        argv,
        "-I",
        [paths.join(bazel_out_base, file) for file in ctx.attr.export_includes] +
        [paths.join(ctx.label.package, file) for file in ctx.attr.export_includes] +
        ctx.attr.export_absolute_includes +
        [paths.join(bin_home, file) for file in ctx.attr.export_absolute_includes],
    )

    sdump_files = []
    args = " ".join(argv).split(" ")
    args_len = len(args)
    for i in range(1, args_len - 1):
        if ".sdump" in args[args_len - i]:
            sdump_files.append(args[args_len - i])

    asserts.set_equals(
        env,
        expected = sets.make(
            [paths.join(bazel_out_base, ctx.label.package, file + ".sdump") for file in ctx.attr.dumps] + [
                paths.join(bin_home, CXA_DEMANGLE),
            ],
        ),
        actual = sets.make(sdump_files),
    )

    return analysistest.end(env)

def _test_arg_set_correctly(env, argv, arg_name, expected):
    arg = get_arg_value(argv, arg_name)
    asserts.true(
        env,
        arg == expected,
        "%s is not set correctly: expected %s, actual %s" % (arg_name, expected, arg),
    )

def _test_arg_set_multi_values_correctly(env, argv, arg_name, expected):
    args = get_arg_values(argv, arg_name)
    asserts.set_equals(
        env,
        expected = sets.make(expected),
        actual = sets.make(args),
    )

def _test_arg_exists(env, argv, arg_name):
    asserts.true(
        env,
        arg_name in argv,
        "arg %s is not found" % arg_name,
    )

_abi_linker_action_test = analysistest.make(
    impl = _abi_linker_action_test_impl,
    attrs = {
        "dumps": attr.string_list(),
        "lib_name": attr.string(),
        "symbol_file": attr.string(),
        "exclude_symbol_versions": attr.string_list(),
        "exclude_symbol_tags": attr.string_list(),
        "export_includes": attr.string_list(),
        "export_absolute_includes": attr.string_list(),
        "_platform_utils": attr.label(default = Label("//build/bazel/platforms:platform_utils")),
    },
    config_settings = CONFIG_SETTING,
)

def _test_abi_linker_action():
    name = "abi_linker_action"
    static_dep_a = name + "_static_dep_a"
    static_dep_b = name + "_static_dep_b"
    test_name = name + "_test"

    cc_library_static(
        name = static_dep_a,
        srcs = ["static_a.cpp"],
        srcs_c = ["static_a.c"],
        export_includes = ["export_includes_static_a"],
        export_absolute_includes = ["export_absolute_includes_static_a"],
        export_system_includes = ["export_system_includes_static_a"],
        local_includes = ["local_includes_static_a"],
        absolute_includes = ["absolute_includes_static_a"],
        tags = ["manual"],
    )

    cc_library_static(
        name = static_dep_b,
        srcs = ["static_b.cpp"],
        srcs_c = ["static_b.c"],
        deps = [":" + static_dep_a],
        export_includes = ["export_includes_static_b"],
        export_absolute_includes = ["export_absolute_includes_static_b"],
        export_system_includes = ["export_system_includes_static_b"],
        local_includes = ["local_includes_static_b"],
        absolute_includes = ["absolute_includes_static_b"],
        tags = ["manual"],
    )

    symbol_file = "shared_a.map.txt"
    exclude_symbol_versions = ["30", "31"]
    exclude_symbol_tags = ["func_1", "func_2"]

    cc_library_shared(
        name = name,
        srcs = ["shared.cpp"],
        srcs_c = ["shared.c"],
        deps = [":" + static_dep_b],
        export_includes = ["export_includes_shared"],
        export_absolute_includes = ["export_absolute_includes_shared"],
        export_system_includes = ["export_system_includes_shared"],
        local_includes = ["local_includes_shared"],
        absolute_includes = ["absolute_includes_shared"],
        has_stubs = True,
        abi_checker_symbol_file = symbol_file,
        abi_checker_exclude_symbol_versions = exclude_symbol_versions,
        abi_checker_exclude_symbol_tags = exclude_symbol_tags,
        tags = ["manual"],
    )

    _abi_linker_action_test(
        name = test_name,
        target_under_test = name + "_abi_dump",
        dumps = [
            static_dep_a + ".static_a.cpp",
            static_dep_b + ".static_b.cpp",
            name + "__internal_root.shared.cpp",
            static_dep_a + ".static_a.c",
            static_dep_b + ".static_b.c",
            name + "__internal_root.shared.c",
        ],
        lib_name = name,
        symbol_file = symbol_file,
        exclude_symbol_versions = exclude_symbol_versions,
        exclude_symbol_tags = exclude_symbol_tags,
        export_includes = [
            "export_includes_shared",
            "export_system_includes_shared",
            "export_includes_static_a",
            "export_system_includes_static_a",
            "export_includes_static_b",
            "export_system_includes_static_b",
        ],
        export_absolute_includes = [
            "export_absolute_includes_shared",
            "export_absolute_includes_static_a",
            "export_absolute_includes_static_b",
        ],
    )

    return test_name

def _abi_diff_action_test_impl(ctx):
    env = analysistest.begin(ctx)
    bin_home = analysistest.target_bin_dir_path(env)
    bazel_out_base = paths.join(bin_home, ctx.label.package)
    actions = analysistest.target_actions(env)
    print(actions)
    diff_actions = [a for a in actions if a.mnemonic == "AbiDiff"]

    asserts.true(
        env,
        len(diff_actions) == 1,
        "Abi diff action not found: %s" % diff_actions,
    )

    action = diff_actions[0]
    lsdump_file = paths.join(bazel_out_base, ctx.attr.lib_name + ".so.lsdump")
    sdk_version, sdk_final = _find_abi_config(ctx)
    ref_dump = paths.join(
        REF_DUMPS_HOME,
        "platform",
        str(sdk_version),
        str(BITNESS),
        ARCH,
        "source-based",
        ctx.attr.lib_name + ".so.lsdump",
    )
    asserts.set_equals(
        env,
        expected = sets.make([
            lsdump_file,
            ABI_DIFF,
            ref_dump,
        ]),
        actual = sets.make([
            file.path
            for file in action.inputs.to_list()
        ]),
    )

    diff_file = paths.join(bazel_out_base, ".".join([ctx.attr.lib_name, "so", str(sdk_version), "abidiff"]))
    asserts.set_equals(
        env,
        expected = sets.make([diff_file]),
        actual = sets.make([
            file.path
            for file in action.outputs.to_list()
        ]),
    )

    argv = action.argv
    _test_arg_set_correctly(env, argv, "-o", diff_file)
    _test_arg_set_correctly(env, argv, "-old", ref_dump)
    _test_arg_set_correctly(env, argv, "-new", lsdump_file)
    _test_arg_set_correctly(env, argv, "-lib", ctx.attr.lib_name)
    _test_arg_set_correctly(env, argv, "-arch", ARCH)
    _test_arg_exists(env, argv, "-allow-unreferenced-changes")
    _test_arg_exists(env, argv, "-allow-unreferenced-elf-symbol-changes")
    _test_arg_exists(env, argv, "-allow-extensions")
    _test_arg_set_correctly(env, argv, "-target-version", str(sdk_version + 1))

    return analysistest.end(env)

_abi_diff_action_test = analysistest.make(
    impl = _abi_diff_action_test_impl,
    attrs = {
        "lib_name": attr.string(),
        "_platform_utils": attr.label(default = Label("//build/bazel/platforms:platform_utils")),
    },
    config_settings = CONFIG_SETTING,
)

def _test_abi_diff_action():
    name = "abi_diff_action"
    test_name = name + "_test"

    cc_library_shared(
        name = name,
        srcs = ["shared.cpp"],
        tags = ["manual"],
    )

    lib_name = "lib" + name
    abi_dump_name = name + "_abi_dump_new"
    abi_dump(
        name = abi_dump_name,
        shared = name + "_stripped",
        root = name + "__internal_root",
        soname = lib_name + ".so",
        enabled = True,
        abi_ref_dumps_platform = "//build/bazel/rules/abi/abi-dumps/platform:bp2build_all_srcs",
        ref_dumps_home = "build/bazel/rules/abi/abi-dumps",
        tags = ["manual"],
    )

    _abi_diff_action_test(
        name = test_name,
        target_under_test = abi_dump_name,
        lib_name = lib_name,
    )

    return test_name

def _find_abi_config(ctx):
    sdk_version = str(product_vars["Platform_sdk_version"])
    sdk_version = int(parse_apex_sdk_version(sdk_version))
    sdk_final = product_vars["Platform_sdk_final"] == "true"

    return sdk_version, sdk_final

def abi_dump_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _test_abi_linker_action(),
            _test_abi_diff_action(),
        ],
    )
