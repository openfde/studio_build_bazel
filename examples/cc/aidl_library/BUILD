# This BUILD file mimics what bp2build will convert cc modules with aidl srcs to

load("//build/bazel/rules/cc:aidl_library.bzl", "cc_aidl_library")
load("//build/bazel/rules/aidl:library.bzl", "aidl_library")
load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")
load("//build/bazel/rules/cc:cc_library_static.bzl", "cc_library_static")
load("//build/bazel/rules/cc:cc_binary.bzl", "cc_binary")

aidl_library(
    name = "A2",
    srcs = ["aidl/A2/IBar.aidl"],
    include_dir = "aidl",
)

aidl_library(
    name = "A1",
    srcs = [
        "aidl/A1/IFoo.aidl",
        ":A2",
    ],
    include_dir = "aidl",
)

cc_aidl_library(
    name = "A1_cc_aidl_library",
    deps = [":A1"],
)

cc_library_shared(
    name = "foo",
    srcs = ["foo.cpp"],
    dynamic_deps = [
        "//frameworks/native/libs/binder:libbinder",
        "//system/core/libutils:libutils",
    ],
    whole_archive_deps = [
        "A1_cc_aidl_library",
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
