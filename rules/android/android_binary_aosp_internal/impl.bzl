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
load("@rules_android//rules:utils.bzl", "get_android_toolchain")
load("@rules_android//rules/android_binary_internal:impl.bzl", "finalize", _BASE_PROCESSORS = "PROCESSORS")
load("@rules_android//rules:native_deps.bzl", "DEFAULT_NATIVE_DEP_SUBPROCESSORS", _process_native_deps_base = "process")
load("@bazel_tools//tools/cpp:toolchain_utils.bzl", "find_cpp_toolchain")

load("//build/bazel/rules/apex:cc.bzl", "has_cc_stubs")
load("//build/bazel/rules/common:api.bzl", "api")

CollectedCcStubsInfo = provider(
    "Tracks cc stub libraries to exclude from APK packaging.",
    fields = {
        "stubs": "A depset of Cc stub library files",
    }
)

_ATTR_ASPECTS = ["deps", "dynamic_deps", "implementation_dynamic_deps", "system_dynamic_deps"]

def _collect_cc_stubs_aspect_impl(_target, ctx):
    stubs = []
    for attr in _ATTR_ASPECTS:
        if hasattr(ctx.rule.attr, attr):
            for dep in getattr(ctx.rule.attr, attr):
                if has_cc_stubs(dep):
                    stubs.append(dep[CcSharedLibraryInfo].linker_input)
    
    return [CollectedCcStubsInfo(stubs = depset(stubs))]

collect_cc_stubs_aspect = aspect(
    implementation = _collect_cc_stubs_aspect_impl,
    attr_aspects = ["*"],
)

def _collect_cc_stubs_rule_impl(ctx):
    out_file = ctx.actions.declare_file(ctx.label.name + "_cc_stubs.txt")
    stubs = []
    for dep in ctx.attr.deps:
        stubs.extend(dep[CollectedCcStubsInfo].stubs.to_list())

    ctx.actions.write(
        output = out_file,
        content = "\n".join([str(stub) for stub in stubs])        
    )

    return [CollectedCcStubsInfo(stubs = depset(transitive = stubs)), DefaultInfo(files = depset([out_file]))]

collect_cc_stubs = rule(
    implementation = _collect_cc_stubs_rule_impl,
    attrs = {
        "deps": attr.label_list(aspects = [collect_cc_stubs_aspect]),
    },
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
    cc_toolchain = find_cpp_toolchain(ctx)
    feature_configuration = cc_common.configure_features(
        ctx = ctx,
        cc_toolchain = cc_toolchain,
        requested_features = ctx.features,
        unsupported_features = ctx.disabled_features,
    )
    linker_inputs = [dep[CcSharedLibraryInfo].linker_input]
    for dyndep in dep[CcSharedLibraryInfo].dynamic_deps.to_list():
        # TODO(b/288296782): This is prone to failure if the packing order changes.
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

def _process_cc_stub_libs_aosp(ctx, **_unused_ctxs):
    if not hasattr(ctx.attr, "_aosp_cc_stub_libs"):
        fail("Expected _aosp_cc_stub_libs attr to exist")
    
    providers = _collect_cc_stubs_rule_impl(ctx)
    print(providers)
    return ProviderInfo(
        name = "AospCcStubsInfo",
        value = struct(providers = providers),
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
PROCESSORS = processing_pipeline.prepend(
    processing_pipeline.replace(
        _BASE_PROCESSORS,
        ManifestProcessor = _process_manifest_aosp,
        NativeLibsProcessor = _process_native_deps_aosp,
    ),
    #AospCcStubProcessor = _process_cc_stub_libs_aosp,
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
