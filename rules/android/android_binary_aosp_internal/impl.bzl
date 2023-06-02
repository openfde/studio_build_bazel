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
load("//build/bazel/rules/common:api.bzl", "api")
load("@bazel_tools//tools/cpp:toolchain_utils.bzl", "find_cpp_toolchain", "use_cpp_toolchain")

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

def _get_so_file(filename, lst):
    # This seems like the worst possible way to get a File from a string filename.
    for f in lst:
        if f.short_path == filename:
            return f
    return None

def _process_cc_shared_libraries(ctx, **_unused_ctxs):
    """For all deps, convert CcSharedLibraryInfo into CcInfos."""
    cc_toolchain = find_cpp_toolchain(ctx)
    feature_configuration = cc_common.configure_features(
        ctx = ctx,
        cc_toolchain = cc_toolchain,
        requested_features = ctx.features,
        unsupported_features = ctx.disabled_features,
    )

    providers = []
    all_deps_to_check = []

    # Get transitive closure of all CcInfo and CcSharedLibraryInfo deps
    for dep in ctx.attr.deps:
        if CcInfo in dep or CcSharedLibraryInfo in dep:
            all_deps_to_check.append(dep)

        # TODO(tedx): Handle transitive dynamic deps here.

    # Append all CcInfos to provider list, and convert all CcSharedLibraryInfo into CcInfo
    for dep in all_deps_to_check:
        if CcInfo in dep:
            providers.append(dep[CcInfo])
        if CcSharedLibraryInfo in dep:
            so_path = dep.label.package + "/" + dep.label.name + ".so"
            so_file = _get_so_file(so_path, dep.files.to_list())
            if not so_file:
                fail("Expected " + so_path + " in generated files.")

            # Significantly cribbed from cc_import():
            # https://cs.opensource.google/bazel/bazel/+/master:src/main/starlark/builtins_bzl/common/cc/cc_import.bzl;l=97
            library_to_link = cc_common.create_library_to_link(
                actions = ctx.actions,
                feature_configuration = feature_configuration,
                cc_toolchain = cc_toolchain,
                static_library = None,
                pic_static_library = None,
                dynamic_library = so_file,
                interface_library = None,
                alwayslink = True,  # TODO(tedx): determine this somehow
            )
            linker_input = cc_common.create_linker_input(
                libraries = depset([library_to_link]),
                owner = ctx.label,
                user_link_flags = ["-L" + dep.label.package]
            )
            linking_context = cc_common.create_linking_context(
                linker_inputs = depset([linker_input]),
            )
            (compilation_context, _) = cc_common.compile(
                actions = ctx.actions,
                feature_configuration = feature_configuration,
                cc_toolchain = cc_toolchain,
                public_hdrs = [],
                name = ctx.label.name,
            )
            cc_info = CcInfo(compilation_context = compilation_context, linking_context = linking_context)
            providers.append(cc_info)

    merged_cc_infos = cc_common.merge_cc_infos(cc_infos = providers)
    return ProviderInfo(
        name = "cc_shared_ctx",
        value = struct(providers = [merged_cc_infos]),
    )

# (b/274150785)  validation processor does not allow min_sdk that are a string
PROCESSORS = processing_pipeline.append(
    processing_pipeline.replace(
        _BASE_PROCESSORS,
        ManifestProcessor = _process_manifest_aosp,
    ),
    CcSharedLibraryProcessor = _process_cc_shared_libraries,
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
