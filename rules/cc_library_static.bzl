load(":cc_library_common.bzl", "cc_library_common")

def cc_library_static(name, **kwargs):
    "Bazel macro to correspond with the cc_library_static Soong module."
    return cc_library_common(name, *kwargs)

def get_static_name(name):
    return _get_lib_name(name, "static")
