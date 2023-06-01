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

cc_test(
    name = "main",
    srcs = ["main.c"],
    deps = [
        ":rusty_lib",
    ],
)
