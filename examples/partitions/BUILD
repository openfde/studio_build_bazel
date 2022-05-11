load("//build/bazel/rules/partitions:system_image.bzl", "system_image")
load("//build/bazel/rules/partitions:avb.bzl", "avb")
package(default_visibility = ["//visibility:public"])

system_image(
    name = "system_image",
    avb = ":avb",
    deps = [
        "//build/bazel/examples/apex/minimal:build.bazel.examples.apex.minimal",
    ]
)

avb(
    name = "avb",
    key = "//external/avb/test:data/testkey_rsa2048.pem",
    algorithm = "SHA256_RSA2048",
    rollback_index_location = 1,
)
