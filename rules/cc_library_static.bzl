load("//build/bazel/rules:cc_include_helpers.bzl", "cc_library_header_suite")
load("//build/bazel/rules:cc_library_static_no_header_suite.bzl",  _cc_library_static="cc_library_static_no_header_suite")

def cc_library_static(
        name,
        srcs = [],
        deps = [],
        hdrs = [],
        copts = [],
        includes = [],
        local_include_dirs = [],
        native_bridge_supported = False, # TODO: not supported yet.
        **kwargs):
    "Bazel macro to correspond with the cc_library_static Soong module."
    include_deps = cc_library_header_suite(local_include_dirs)

    # combine deps and include deps
    all_deps = deps + include_deps

    _cc_library_static(
        name,
        srcs = srcs,
        deps = all_deps,
        hdrs = hdrs,
        copts = copts,
        includes = includes,
        local_include_dirs = local_include_dirs,
        native_bridge_supported = native_bridge_supported,
        **kwargs)

