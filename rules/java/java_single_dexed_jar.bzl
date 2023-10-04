# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

"""A rule extending java_library to produce dexed jars.
"""

load("@bazel_skylib//lib:paths.bzl", "paths")
load("@bazel_skylib//rules:common_settings.bzl", "BuildSettingInfo")
load(
    "@rules_android//rules:android_neverlink_aspect.bzl",
    "StarlarkAndroidNeverlinkInfo",
    "android_neverlink_aspect",
)
load("@rules_android//rules:attrs.bzl", rules_android_attr_utils = "attrs")
load("@rules_android//rules:common.bzl", "common")
load("@rules_android//rules:java.bzl", "java")
load(
    "@rules_android//rules:utils.bzl",
    "get_android_sdk",
    "get_android_toolchain",
    "utils",
)
load("//build/bazel/rules/common:api.bzl", "api_from_product")
load("//build/bazel/rules/common:sdk_version.bzl", "sdk_version")
load("//build/bazel/rules/java:sdk_transition.bzl", "sdk_transition")

_DEX_MEMORY = 4096
_DEX_THREADS = 5

# Resource hint for dexing
def _resource_set_for_monolithic_dexing(
        os,  # @unused
        input_count):  # @unused
    return {"cpu": _DEX_THREADS, "memory": _DEX_MEMORY}

def _create_deploy_jar(ctx, stem, java_info):
    deploy_jar = ctx.actions.declare_file(stem + ".jar")
    transitive_inputs = []
    transitive_inputs.append(java_info.transitive_runtime_jars)
    if hasattr(java_info, "compilation_info"):
        compilation_info = java_info.compilation_info
        if hasattr(compilation_info, "runtime_classpath"):
            transitive_inputs.append(compilation_info.runtime_classpath)
    inputs = depset(transitive = transitive_inputs)
    args = ctx.actions.args()
    args.add_all("--sources", inputs)
    args.use_param_file("@%s")
    args.set_param_file_format("multiline")
    args.add("--output", deploy_jar)
    args.add("--normalize")
    ctx.actions.run(
        inputs = inputs,
        outputs = [deploy_jar],
        arguments = [args],
        progress_message = "Merging into %s" % deploy_jar.short_path,
        mnemonic = "JavaSingleJar",
        executable = ctx.executable._singlejar,
    )
    return deploy_jar

def _common_dexing_args(ctx, deploy_jar, dexed_jar):
    add_android_platform_build_flag = False
    if not sdk_version.is_stable(sdk_version.sdk_spec_from(ctx.attr.sdk_version)):
        add_android_platform_build_flag = True

    api = api_from_product(struct(
        platform_sdk_final = ctx.attr._platform_sdk_final[BuildSettingInfo].value,
        platform_sdk_version = ctx.attr._platform_sdk_version[BuildSettingInfo].value,
        platform_sdk_codename = ctx.attr._platform_sdk_codename[BuildSettingInfo].value,
        platform_version_active_codenames = ctx.attr._platform_version_active_codenames[BuildSettingInfo].value,
    ))
    min_sdk_version = api.final_or_future(api.effective_version(
        sdk_version.api_level_string_with_fallback(
            api_level_string = ctx.attr.min_sdk_version,
            sdk_version = ctx.attr.sdk_version,
        ),
    ))
    if min_sdk_version == api.FUTURE_API_LEVEL:
        min_sdk_version = ctx.attr._platform_sdk_version[BuildSettingInfo].value
        add_android_platform_build_flag = True

    args = ctx.actions.args()
    args.add("--min-api", min_sdk_version)
    if add_android_platform_build_flag:
        args.add("--android-platform-build")
    args.add("--output", dexed_jar)
    args.add(deploy_jar)
    return args

def _create_optimize_action(ctx, deploy_jar, common_args, transitive_proguard_spec_providers, dexed_jar):
    opt_args = ctx.actions.args()

    proguard_specs = depset(
        direct = ctx.files._global_aosp_proguard_specs + ctx.files.proguard_specs,
        transitive = [
            proguard_spec_provider.specs
            for proguard_spec_provider in transitive_proguard_spec_providers
        ],
    )
    opt_args.add_all(proguard_specs, before_each = "--pg-conf")

    if ctx.attr.proguard_compatibility:
        opt_args.add("--force-proguard-compatibility")

    android_jar = get_android_sdk(ctx).android_jar
    opt_args.add("--lib", android_jar)

    neverlink_infos = utils.collect_providers(StarlarkAndroidNeverlinkInfo, ctx.attr.deps, ctx.attr.exports)
    neverlink_jars = depset(transitive = [info.transitive_neverlink_libraries for info in neverlink_infos])
    opt_args.add_all(neverlink_jars, before_each = "--lib")

    opt_args.add("--release")

    # TODO: b/306008392 - support map ID templates https://cs.android.com/android/platform/superproject/main/+/main:build/soong/java/dex.go;l=316-322;drc=db2d35b8ac5753a960a4d65d8ea8325f1048c964

    java.run(
        ctx = ctx,
        host_javabase = common.get_host_javabase(ctx),
        executable = get_android_toolchain(ctx).r8.files_to_run,
        arguments = [common_args, opt_args],
        inputs = depset([android_jar, deploy_jar] + proguard_specs.to_list(), transitive = [neverlink_jars]),
        outputs = [dexed_jar],
        mnemonic = "AndroidR8",
        progress_message = "R8 Optimizing, Desugaring, and Dexing %{label}",
    )

def _java_single_dexed_jar_impl(ctx):
    # Extend java_library
    parent_providers = experimental_java_library_export_do_not_use.bazel_java_library_rule(
        ctx = ctx,
        srcs = ctx.files.srcs,
        deps = ctx.attr.deps,
        runtime_deps = ctx.attr.runtime_deps,
        plugins = ctx.attr.plugins,
        exports = ctx.attr.exports,
        exported_plugins = ctx.attr.exported_plugins,
        resources = ctx.files.resources,
        javacopts = ctx.attr.javacopts,
        neverlink = ctx.attr.neverlink,
        # Handle proguard specs manually in this rule as the validation run by java_library on them
        # is not appropriate for a top level module of the kind implemented here.
        proguard_specs = [],
        add_exports = ctx.attr.add_exports,
        add_opens = ctx.attr.add_opens,
    )
    stem = ctx.attr.stem if ctx.attr.stem else ctx.label.name
    java_info = parent_providers["JavaInfo"]
    deploy_jar = _create_deploy_jar(ctx, stem, java_info)

    dexed_jar = ctx.actions.declare_file(paths.join("dex", stem + ".jar"))
    common_args = _common_dexing_args(ctx = ctx, deploy_jar = deploy_jar, dexed_jar = dexed_jar)
    transitive_proguard_spec_providers = utils.collect_providers(
        ProguardSpecProvider,
        ctx.attr.deps,
        ctx.attr.exports,
    )
    if ctx.attr.optimize:
        _create_optimize_action(
            ctx = ctx,
            deploy_jar = deploy_jar,
            common_args = common_args,
            transitive_proguard_spec_providers = transitive_proguard_spec_providers,
            dexed_jar = dexed_jar,
        )
    else:
        ctx.actions.run(
            executable = ctx.executable._d8,
            inputs = [deploy_jar],
            outputs = [dexed_jar],
            arguments = [common_args],
            progress_message = "Dexing %{label}",
            mnemonic = "AndroidDexer",
            use_default_shell_env = True,
            resource_set = _resource_set_for_monolithic_dexing,
            toolchain = "@rules_android//toolchains/android:toolchain_type",
        )

    return [
        p
        for p in parent_providers.values()
        if type(p) not in (type(DefaultInfo()), type(ProguardSpecProvider(depset())))
    ] + [
        DefaultInfo(files = depset([deploy_jar, dexed_jar] + parent_providers["DefaultInfo"].files.to_list())),
        ProguardSpecProvider(depset(ctx.files.proguard_specs, transitive = transitive_proguard_spec_providers)),
    ]

_SDK_VERSION_DOC = """If not blank, set to the version of the sdk to compile
against. Defaults to an empty string, which compiles the module against the
private platform APIs. Values are of one of the following forms: 1) numerical
API level, 'current', 'none', or 'core_platform' 2) An SDK kind with an API
level: '<sdk kind>_<API level>' See build/bazel/java/sdk_version.bzl for the
complete and up to date list of SDK kinds. If the SDK kind is empty, it will be
set to public."""

_MIN_SDK_VERSION_DOC = """If not blank, set the minimum version of the sdk that
the compiled artifacts will run against. Defaults to sdk_version if not set. See
sdk_version for possible values."""

java_single_dexed_jar = rule(
    implementation = _java_single_dexed_jar_impl,
    cfg = sdk_transition,
    attrs = rules_android_attr_utils.replace(
        experimental_java_library_export_do_not_use.JAVA_LIBRARY_ATTRS,
        deps = attr.label_list(
            allow_files = [".jar"],
            providers = [[CcInfo], [JavaInfo]],
            aspects = [android_neverlink_aspect],
        ),
        exports = attr.label_list(
            providers = [[CcInfo], [JavaInfo]],
            aspects = [android_neverlink_aspect],
        ),
    ) | {
        "min_sdk_version": attr.string(
            doc = _MIN_SDK_VERSION_DOC,
        ),
        "sdk_version": attr.string(doc = _SDK_VERSION_DOC),
        "java_version": attr.string(
            doc = "If not blank, set the java version passed to javac as -source and -target.",
        ),
        "stem": attr.string(doc = "Set the name of the output. If not set, `name` is used."),
        "optimize": attr.bool(
            default = False,
            doc = "If false, disable all optimization.",
        ),
        "proguard_compatibility": attr.bool(
            default = True,
            doc = "If true, runs R8 in Proguard compatibility mode, otherwise runs R8 in full mode.",
        ),
        "_global_aosp_proguard_specs": attr.label(
            allow_files = True,
            default = "//build/make/core:global_proguard_flags",
        ),
        "_platform_sdk_final": attr.label(
            default = "//build/bazel/product_config:platform_sdk_final",
            doc = "PlatformSdkFinal product variable",
        ),
        "_platform_sdk_version": attr.label(
            default = "//build/bazel/product_config:platform_sdk_version",
            doc = "PlatformSdkVersion product variable",
        ),
        "_platform_sdk_codename": attr.label(
            default = "//build/bazel/product_config:platform_sdk_codename",
            doc = "PlatformSdkCodename product variable",
        ),
        "_platform_version_active_codenames": attr.label(
            default = "//build/bazel/product_config:platform_version_active_codenames",
            doc = "PlatformVersionActiveCodenames product variable",
        ),
        "_host_javabase": attr.label(
            cfg = "exec",
            default = Label("@rules_android//tools/jdk:current_java_runtime"),
        ),
        "_allowlist_function_transition": attr.label(
            default = "@bazel_tools//tools/allowlists/function_transition_allowlist",
        ),
        "_singlejar": attr.label(
            default = Label("@bazel_tools//tools/jdk:singlejar"),
            cfg = "exec",
            allow_single_file = True,
            executable = True,
        ),
        "_d8": attr.label(
            default = Label("//prebuilts/r8:d8_binary_deploy.jar"),
            cfg = "exec",
            allow_single_file = True,
            executable = True,
        ),
    },
    outputs = {
        "classjar": "lib%{name}.jar",
        "sourcejar": "lib%{name}-src.jar",
    },
    toolchains = [
        "@bazel_tools//tools/jdk:toolchain_type",
        "@rules_android//toolchains/android:toolchain_type",
        "@rules_android//toolchains/android_sdk:toolchain_type",
    ],
    fragments = ["android", "java", "cpp"],
)
