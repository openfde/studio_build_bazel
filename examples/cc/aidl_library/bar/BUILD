load("//build/bazel/rules/cc:aidl_library.bzl", "cc_aidl_library")
load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")

# if :bar is built after //build/bazel/examples/cc/aidl_library/foo
# the generated stub code in //build/bazel/examples/cc/aidl_library/foo/...
# are reused because the target aspect generates the same actions
cc_library_shared(
    name = "bar",
    srcs = ["bar.cpp"],
    deps = [":CCA2"],
    implementation_deps = ["//frameworks/native/libs/binder:libbinder_headers"]
)

# use aidl_library from another package
cc_aidl_library(
    name = "CCA2",
    deps = ["//build/bazel/examples/cc/aidl_library/foo:A1",],
    visibility=["//visibility:public"],
)
