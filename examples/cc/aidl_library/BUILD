# This BUILD file mimics what bp2build will convert cc modules with aidl srcs to

load("//build/bazel/rules/cc:aidl_library.bzl", "cc_aidl_library")
load("//build/bazel/rules/aidl:library.bzl", "aidl_library")
load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")
load("//build/bazel/rules/cc:cc_library_static.bzl", "cc_library_static")
load("//build/bazel/rules/cc:cc_binary.bzl", "cc_binary")

# Prototype: Expanded BUILD of aidl_interface
aidl_library(
    name = "A1",
    srcs = ["aidl/A1/IFoo.aidl"],
    include_dir = "aidl",
)

cc_aidl_library(
    name = "A1_cc_aidl_library",
    deps = [":A1"],
)

aidl_library(
    name = "A2",
    srcs = ["aidl/A2/IBar.aidl"],
    deps = [":A1"],
)

cc_aidl_library(
    name = "A2_cc_aidl_library",
    deps = [":A2"]
    # with aspect, we don't need to specify the dependency edge to A1_cc_aidl_library
    # dynamic_deps = [":A1_cc_aidl_library"]
)

cc_library_shared(
    name = "foo",
    srcs = ["foo.cpp"],
    dynamic_deps = [
        "//frameworks/native/libs/binder:libbinder",
        "//system/core/libutils:libutils",
    ],
    whole_archive_deps = [
        # similar to A2_cc_aidl_library, foo doesn't need to depend on A1_cc_aidl_library explicitly
        ":A2_cc_aidl_library",
    ],
)

cc_library_static(
    name = "foo_bp2build_cc_library_static",
    srcs = ["foo.cpp"],
    whole_archive_deps = [
        "A1_cc_aidl_library",
    ],
    deps = [
        "//frameworks/native/libs/binder:libbinder",
        "//system/core/libutils",
    ],
)

cc_binary(
    name = "program_cc_binary",
    srcs = ["program.cpp"],
    dynamic_deps = [
        "//frameworks/native/libs/binder:libbinder",
        "//system/core/libutils:libutils",
    ],
    whole_archive_deps = [
        "A1_cc_aidl_library",
    ],
)
