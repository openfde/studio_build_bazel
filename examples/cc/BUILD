load("//build/bazel/rules/cc:aidl_library.bzl", "cc_aidl_library")
load("//build/bazel/rules/aidl:library.bzl", "aidl_library")
load("//build/bazel/rules/cc:cc_library_static.bzl", "cc_library_static")
load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")
load("//build/bazel/rules/cc:cc_proto.bzl", "cc_proto_library")

aidl_library(
    name = "android",
    srcs = glob(["aidl/android/**/*.aidl"]),
    include_dir = "aidl",
    # deps = ["services"],
)

aidl_library(
    name = "services",
    srcs = glob(["aidl/services/**/*.aidl"]),
    deps = [":android"]
)

cc_aidl_library(
    name = "cal",
    deps = [
        ":services",
    ],
)

cc_library_shared(
    name = "foo",
    srcs = ["foo.cpp"],
    deps = [":cal"],
    implementation_deps = [
        "//frameworks/native/libs/binder:libbinder_headers",
    ]
)
