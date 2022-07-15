# This BUILD file mimics what bp2build will convert cc modules with aidl srcs to
# Example for how aidl srcs will be handled for cc library

load("//build/bazel/rules/cc:aidl_library.bzl",  "cc_aidl_library")
load("//build/bazel/rules/aidl:library.bzl", "aidl_library")
load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")
load("//build/bazel/rules/cc:cc_library_static.bzl", "cc_library_static")
load("//build/bazel/rules/cc:cc_binary.bzl", "cc_binary")

package(
    default_visibility = ["//visibility:public"],
)

aidl_library(
    name = "A1",
    srcs = ["aidl/A1/IFoo.aidl"],
    include_dir = "aidl",
)

cc_aidl_library(
    name = "A1_cc_aidl_library",
    aidl_libraries = [":A1"],
)
 
cc_library_shared(
    name = "foo",
    srcs = ["foo.cpp"],
    whole_archive_deps = [
        "A1_cc_aidl_library",
    ],
    dynamic_deps = [
        "//frameworks/native/libs/binder:libbinder",
        "//system/core/libutils:libutils",
    ]
)

cc_library_static(
    name = "foo_bp2build_cc_library_static",
    srcs = ["foo.cpp"],
    whole_archive_deps = [
        "A1_cc_aidl_library",
    ],
    deps = [
        "//frameworks/native/libs/binder:libbinder",
        "//system/core/libutils:libutils",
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
