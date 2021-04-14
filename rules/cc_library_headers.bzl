load("//build/bazel/rules:cc_library_static_no_header_suite.bzl", _cc_library_static= "cc_library_static_no_header_suite")

def cc_library_headers(
        name,
        deps = [],
        hdrs = [],
        includes = [],
        native_bridge_supported = False, # TODO: not supported yet.
        **kwargs):
    "Bazel macro to correspond with the cc_library_headers Soong module."

    _cc_library_static(
        name = name,
        deps = deps,
        hdrs = hdrs,
        includes = includes,
        native_bridge_supported = native_bridge_supported,
        **kwargs
    )

