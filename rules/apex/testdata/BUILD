load("//build/bazel/rules/android:android_app_certificate.bzl", "android_app_certificate")

exports_files([
    "devkey.priv",
    "devkey.pub",
])

filegroup(
    name = "dev-keystore",
    srcs = ["devkey.keystore"],
    visibility = ["//visibility:public"],
)