def llvm_prebuilt_library_static(
    name,
    copts = [],
    srcs = [],
    includes = [],
    **kwargs):
    "Bazel macro to correspond with the llvm_prebuilt_library_static Soong module."

    # FIXME - use native.cc_import here once we actually have some srcs from GetTargetProperties?

