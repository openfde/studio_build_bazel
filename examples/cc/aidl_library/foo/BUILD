load("//build/bazel/rules/cc:aidl_library.bzl",  "cc_aidl_library")
load("//build/bazel/rules/aidl:library.bzl", "aidl_library")
load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")
load("//build/bazel/rules/cc:cc_library_static.bzl", "cc_library_static")

package(
    default_visibility = ["//visibility:public"],
)

aidl_library(
    name = "cc_aidl_library",
    srcs = glob(["aidl/A1/**/*.aidl"]),
)

cc_aidl_library(
    name = "foo_cc_aidl_library",
    aidl_libraries = [":cc_aidl_library"],
)

cc_library_shared(
    name = "foo",
    srcs = ["foo.cpp"],
    whole_archive_deps = [
        "foo_cc_aidl_library",
    ],
    dynamic_deps = [
        "//frameworks/native/libs/binder:libbinder",
        "//system/core/libutils:libutils",
    ]
)

cc_library_static(
    name = "foo_bp2build_cc_library_static",
    srcs = ["foo.cpp"],
    deps = [
        "foo_cc_aidl_library",
        "//frameworks/native/libs/binder:libbinder",
        "//system/core/libutils:libutils",
    ],
)

