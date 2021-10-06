load(":cc_library_common.bzl", "add_lists_defaulting_to_none", "system_dynamic_deps_defaults")
load(":cc_library_static.bzl", "cc_library_static")
load(":stl.bzl", "shared_stl_deps")
# load("@rules_cc//examples:experimental_cc_shared_library.bzl", "cc_shared_library", _CcSharedLibraryInfo = "CcSharedLibraryInfo")
# load(":stripped_shared_library.bzl", "stripped_shared_library")
# load(":generate_toc.bzl", "shared_library_toc", _CcTocInfo = "CcTocInfo")

# CcTocInfo = _CcTocInfo
# CcSharedLibraryInfo = _CcSharedLibraryInfo

def cc_binary(
        name,
        dynamic_deps = [],
        implementation_dynamic_deps = [],

        srcs = [],
        srcs_c = [],
        srcs_as = [],
        copts = [],
        cppflags = [],
        conlyflags = [],
        asflags = [],
        implementation_deps = [],
        deps = [],
        whole_archive_deps = [],
        system_dynamic_deps = None,
        export_includes = [],
        export_system_includes = [],
        local_includes = [],
        absolute_includes = [],
        linkshared = None,
        linkopts = [],
        rtti = False,
        use_libcrt = True,
        stl = "",
        additional_linker_inputs = None,
        strip = {},
        **kwargs):
    "Bazel macro to correspond with the cc_library_shared Soong module."

    root_name = name + "_root"

    features = []
    if "features" in kwargs:
      features.extend(kwargs["features"])
    if linkshared:
      features.extend(["-shared_flag", "static_flag"])
    if not use_libcrt:
        features += ["-use_libcrt"]

    if system_dynamic_deps == None:
        system_dynamic_deps = system_dynamic_deps_defaults

    stl_static, stl_shared = shared_stl_deps(stl)

    # The static library at the root of the shared library.
    # This may be distinct from the static version of the library if e.g.
    # the static-variant srcs are different than the shared-variant srcs.
    cc_library_static(
        name = root_name,
        srcs = srcs,
        srcs_c = srcs_c,
        srcs_as = srcs_as,
        copts = copts,
        cppflags = cppflags,
        conlyflags = conlyflags,
        asflags = asflags,
        local_includes = local_includes,
        absolute_includes = absolute_includes,
        # linkopts = linkopts,
        rtti = rtti,
        stl = stl,
        dynamic_deps = dynamic_deps,
        implementation_deps = implementation_deps,
        implementation_dynamic_deps = implementation_dynamic_deps,
        system_dynamic_deps = system_dynamic_deps,
        deps = deps + whole_archive_deps + stl_static,
        features = features,
        alwayslink = True,
    )

    binary_dynamic_deps = add_lists_defaulting_to_none(dynamic_deps, system_dynamic_deps,
                                                      implementation_dynamic_deps,
                                                      stl_shared)

    native.cc_binary(
        name = name,
        deps = [root_name] + deps + implementation_deps,
        dynamic_deps = binary_dynamic_deps,
        features = features,
        linkopts = linkopts,
        additional_linker_inputs = additional_linker_inputs,
        **kwargs
    )


