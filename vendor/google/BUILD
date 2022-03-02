load("//build/bazel/rules/apex:mainline_modules.bzl", "build_mainline_modules")

modules = [
    "//build/bazel/examples/apex/minimal:build.bazel.examples.apex.minimal",
    #"//packages/modules/adb/apex:com.android.adbd",
]

build_mainline_modules(
    name = "mainline_modules",
    mainline_modules = modules,
)
