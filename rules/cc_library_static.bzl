load(":cc_library_common.bzl", "cc_library_common", "get_bp2build_lib_name")

def cc_library_static(name, **kwargs):
    "Bazel macro to correspond with the cc_library_static Soong module."
    return cc_library_common(name, True, **kwargs)

def get_bp2build_static_name(name):
    return get_bp2build_lib_name(name, "static")
