load("//build/bazel/rules/cc:aidl_library.bzl", "cc_aidl_library")
load("//build/bazel/rules/aidl:library.bzl", "aidl_library")
load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")

package(
    default_visibility = ["//visibility:public"],
)

aidl_library(
    name = "A2",
    srcs = glob(["aidl/services/A2/**/*.aidl"]),
    include_dir = "aidl/services",
)

aidl_library(
    name = "A3",
    srcs = glob(["aidl/services/A3/**/*.aidl"]),
    include_dir = "aidl",
)

aidl_library(
    name = "A1",
    srcs = glob(["aidl/A1/**/*.aidl"]),
    deps = [":A2", ":A3"],
)

cc_aidl_library(
    name = "CCA1",
    deps = [":A1",],
    visibility=["//visibility:public"],
)

cc_library_shared(
    name = "foo",
    srcs = ["foo.cpp"], # use symbols from A1, A2, A3
    whole_archive_deps = [":CCA1"],
    implementation_deps = [
        "//frameworks/native/libs/binder:libbinder_headers",
    ]
)
