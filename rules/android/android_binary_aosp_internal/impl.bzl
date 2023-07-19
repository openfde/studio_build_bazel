"""
Copyright (C) 2023 The Android Open Source Project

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

load("@rules_android//rules:java.bzl", "java")
load(
    "@rules_android//rules:processing_pipeline.bzl",
    "ProviderInfo",
    "processing_pipeline",
)
load("@rules_android//rules:resources.bzl", _resources = "resources")
load("@rules_android//rules:utils.bzl", "get_android_toolchain", "utils")
load("@rules_android//rules/android_binary_internal:impl.bzl", "finalize", _BASE_PROCESSORS = "PROCESSORS")
load("@bazel_tools//tools/cpp:toolchain_utils.bzl", "find_cpp_toolchain")
load("//build/bazel/rules/apex:cc.bzl", "has_cc_stubs")
load("//build/bazel/rules/common:api.bzl", "api")
load("@rules_android//rules:native_deps.bzl", "DEFAULT_NATIVE_DEP_SUBPROCESSORS", _process_native_deps_base = "process")
load("//build/bazel/platforms:platform_utils.bzl", "platforms")

CollectedCcStubsInfo = provider(
    "Tracks cc stub libraries to exclude from APK packaging.",
    fields = {
        "stubs": "A depset of Cc stub library files",
    },
)

_ATTR_ASPECTS = ["deps", "dynamic_deps", "implementation_dynamic_deps", "system_dynamic_deps", "src", "shared_debuginfo", "shared"]

def _collect_cc_stubs_aspect_impl(_target, ctx):
    stubs = []
    extra_infos = []
    for attr in _ATTR_ASPECTS:
        if hasattr(ctx.rule.attr, attr):
            gotten_attr = getattr(ctx.rule.attr, attr)
            attr_as_list = gotten_attr
            if type(getattr(ctx.rule.attr, attr)) == "Target":
                attr_as_list = [gotten_attr]
            for dep in attr_as_list:
                if has_cc_stubs(dep):
                    stubs.append(dep[CcSharedLibraryInfo].linker_input)
            extra_infos.extend(utils.collect_providers(CollectedCcStubsInfo, attr_as_list))

    for info in extra_infos:
        stubs.extend(info.stubs.to_list())
    return [CollectedCcStubsInfo(stubs = depset(stubs))]

collect_cc_stubs_aspect = aspect(
    implementation = _collect_cc_stubs_aspect_impl,
    attr_aspects = ["*"],
)

def _process_cc_infos_aosp(_ctx, deps):
    """Override the default native_deps.bzl CcInfo provider collector.

    AOSP's cc_library_shared rule emits CcInfo with incomplete compilation
    information, so if a dep contains both CcInfo and CcLibraryInfo, do not
    forward the CcInfo provider.

    Args:
        _ctx: Unused, required for interface compatibility with the native_deps.bzl subprocessor framework.
        deps: List of deps to check providers for.
    Returns:
        List of valid CcInfo providers, if any.
    """
    return [dep[CcInfo] for dep in deps if CcInfo in dep and CcSharedLibraryInfo not in dep]

def _process_cc_shared_library_infos_helper(ctx, dep):
    """For a given dep, convert a CcSharedLibraryInfo provider to a CcInfo by repurposing the linker_input.

    Args:
        ctx: Bazel context, required for toolchain selection.
        dep: Single dep target to analyze.
    Returns:
        CcInfo converted from the CcSharedLibraryInfo.
    """
    if CcSharedLibraryInfo not in dep:
        fail("Expected CcSharedLibraryInfo in dep: " + ctx.label.name)

    stubs_to_ignore = []
    if CollectedCcStubsInfo in dep:
        stubs_to_ignore = dep[CollectedCcStubsInfo].stubs.to_list()
    cc_toolchain = find_cpp_toolchain(ctx)
    feature_configuration = cc_common.configure_features(
        ctx = ctx,
        cc_toolchain = cc_toolchain,
        requested_features = ctx.features,
        unsupported_features = ctx.disabled_features,
    )
    linker_inputs = [dep[CcSharedLibraryInfo].linker_input]
    for dyndep in dep[CcSharedLibraryInfo].dynamic_deps.to_list():
        if dyndep[1] not in stubs_to_ignore:
            linker_inputs.append(dyndep[1])

    # Inspired by cc_import():
    # https://cs.opensource.google/bazel/bazel/+/master:src/main/starlark/builtins_bzl/common/cc/cc_import.bzl;l=97
    linking_context = cc_common.create_linking_context(
        linker_inputs = depset(linker_inputs),
    )
    (compilation_context, _) = cc_common.compile(
        actions = ctx.actions,
        feature_configuration = feature_configuration,
        cc_toolchain = cc_toolchain,
        public_hdrs = [],
        name = ctx.label.name[1:],
    )
    cc_info = CcInfo(compilation_context = compilation_context, linking_context = linking_context)
    return cc_info

def _process_cc_shared_library_infos_aosp(ctx, deps):
    """Entrypoint for CcSharedLibraryInfo provider collection and conversion to CcInfo.

    Args:
        ctx: Bazel context, required for cc toolchain collection in the helper function.
        deps: List of targets to analyze.
    Returns:
        List of CcInfo providers generated from the list of deps contains CcSharedLibraryInfo.
    """
    return [_process_cc_shared_library_infos_helper(ctx, dep) for dep in deps if CcSharedLibraryInfo in dep]

NATIVE_DEP_PROCESSORS = processing_pipeline.append(
    processing_pipeline.replace(
        DEFAULT_NATIVE_DEP_SUBPROCESSORS,
        NativeDepsProcessCcInfos = _process_cc_infos_aosp,
    ),
    NativeDepsProcessCcSharedLibraryInfos = _process_cc_shared_library_infos_aosp,
)

def _get_lib_name_from_ctx(ctx):
    return platforms.get_target_arch(ctx.attr._platform_utils)

def _process_native_deps_aosp_simple(ctx, **_unused_ctxs):
    # determine where in the APK to put the .so files
    lib_dir_name = _get_lib_name_from_ctx(ctx)

    # determine list of stub cc libraries
    stubs_to_ignore = []
    for dep in ctx.attr.deps:
        if CollectedCcStubsInfo in dep:
            stubs_to_ignore = dep[CollectedCcStubsInfo].stubs.to_list()

    # get all CcSharedLibraryInfo linker_inputs
    shared_libs = []
    for dep in ctx.attr.deps:
        if CcSharedLibraryInfo in dep:
            shared_libs.append(dep[CcSharedLibraryInfo].linker_input)

            for dyndep in dep[CcSharedLibraryInfo].dynamic_deps.to_list():
                if dyndep[1] not in stubs_to_ignore:
                    shared_libs.append(dyndep[1])

    shared_lib_files = [lib.libraries[0].dynamic_library for lib in shared_libs]

    libs = dict()
    libs[lib_dir_name] = depset(shared_lib_files)

    return struct(
        name = "native_libs_ctx",
        value = struct(providers = [
            AndroidBinaryNativeLibsInfo(
                libs,
                None,
                None,
            ),
        ]),
    )

def _process_native_deps_aosp(ctx, **_unused_ctxs):
    providers = [
        _process_native_deps_base(
            ctx,
            filename = "nativedeps",
            subprocessors = NATIVE_DEP_PROCESSORS,
        ),
    ]
    return ProviderInfo(
        name = "native_libs_ctx",
        value = struct(providers = providers),
    )

def _process_manifest_aosp(ctx, **unused_ctxs):
    manifest_ctx = _resources.set_default_min_sdk(
        ctx,
        manifest = ctx.file.manifest,
        default = api.default_app_target_sdk(),
        enforce_min_sdk_floor_tool = get_android_toolchain(ctx).enforce_min_sdk_floor_tool.files_to_run,
    )

    return ProviderInfo(
        name = "manifest_ctx",
        value = manifest_ctx,
    )

# (b/274150785)  validation processor does not allow min_sdk that are a string
PROCESSORS = processing_pipeline.replace(
    _BASE_PROCESSORS,
    ManifestProcessor = _process_manifest_aosp,
    NativeLibsProcessor = _process_native_deps_aosp_simple,
)

_PROCESSING_PIPELINE = processing_pipeline.make_processing_pipeline(
    processors = PROCESSORS,
    finalize = finalize,
)

def impl(ctx):
    """The rule implementation.

    Args:
      ctx: The context.

    Returns:
      A list of providers.
    """
    java_package = java.resolve_package_from_label(ctx.label, ctx.attr.custom_package)
    return processing_pipeline.run(ctx, java_package, _PROCESSING_PIPELINE)
