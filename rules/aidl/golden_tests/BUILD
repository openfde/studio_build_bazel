load("//build/bazel/rules/aidl:interface.bzl", "aidl_interface")
load("//build/bazel/rules/aidl:library.bzl", "aidl_library")

aidl_library(
    name = "aidl_library_test",
    srcs = ["Test.aidl"],
    tags = ["manual"],
)

aidl_interface(
    name = "aidl_interface_test",
    tags = ["manual"],
    versions = [
        "1",
        "2",
    ],
    deps = [":aidl_library_test"],
)
