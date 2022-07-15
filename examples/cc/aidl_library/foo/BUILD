load("//build/bazel/rules/cc:aidl_library.bzl", "cc_aidl_library")
load("//build/bazel/rules/aidl:library.bzl", "aidl_library")
load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")

package(
    default_visibility = ["//visibility:public"],
)

aidl_library(
    name = "android",
    srcs = glob(["aidl/android/**/*.aidl"]),
    include_dir = "aidl",
)

aidl_library(
    name = "services",
    srcs = glob(["aidl/services/**/*.aidl"]),
    deps = [":android"]
)

cc_aidl_library(
    name = "services_cc_aidl_library",
    deps = [":services",],
    visibility=["//visibility:public"],
)

cc_library_shared(
    name = "foo",
    srcs = ["foo.cpp"], # use symbols from both :android and :services
    deps = [":services_cc_aidl_library"],
    implementation_deps = [
        "//frameworks/native/libs/binder:libbinder_headers",
    ]
)
