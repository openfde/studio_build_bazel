# TODO: Correctly link rust into our cc macros
# load("//build/bazel/rules/cc:cc_test.bzl", "cc_test")
# load("//build/bazel/rules/cc:cc_binary.bzl", "cc_binary")
load("@rules_cc//cc:defs.bzl", "cc_test")
load("@rules_rust//rust:defs.bzl", "rust_binary", "rust_static_library")

rust_binary(
    name = "hello_world",
    srcs = ["hello_world.rs"],
)

rust_static_library(
    name = "rusty_lib",
    srcs = ["rusty_lib.rs"],
)

# native
cc_binary(
    name = "main",
    srcs = ["main.c"],
    deps = [
        ":rusty_lib",
    ],
)

# TODO: Fix linking error in cc
# ld.lld: error: undefined symbol: my_favorite_number()
cc_test(
    name = "test_cc",
    srcs = ["test.cc"],
    deps = [
        ":rusty_lib",
        "//external/googletest/googletest:libgtest",
        "//external/googletest/googletest:libgtest_main",
        "//external/libcxx:libc++_static",
    ],
)

cc_test(
    name = "test_c",
    srcs = ["test.c"],
    deps = [
        ":rusty_lib",
    ],
)
