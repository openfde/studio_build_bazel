load("//build/bazel/rules/cc:aidl_library.bzl", "cc_aidl_library")
load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")

# if :bar is built after //build/bazel/examples/cc/aidl_library/foo
# the generated stub code in
# //build/bazel/examples/cc/aidl_library/foo:android
# and //build/bazel/examples/cc/aidl_library/foo:services are reused
# because the as
cc_library_shared(
    name = "bar",
    srcs = ["bar.cpp"],
    deps = [
        ":bar_cc_aidl_library",
        # use cc_aidl_library target from another package
        "//build/bazel/examples/cc/aidl_library/foo:services_cc_aidl_library",
    ],
    implementation_deps = [
        "//frameworks/native/libs/binder:libbinder_headers",
    ]
)

# use aidl_library from another package
cc_aidl_library(
    name = "bar_cc_aidl_library",
    deps = ["//build/bazel/examples/cc/aidl_library/foo:android",],
    visibility=["//visibility:public"],
)
