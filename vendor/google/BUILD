load("//build/bazel/rules/apex:mainline_modules.bzl", "apex_aab")

modules = [
    "//build/bazel/examples/apex/minimal:build.bazel.examples.apex.minimal",
]

[
    apex_aab(
        name = "%s_apex_aab" % module[module.index(":") + 1:],
        mainline_module = module,
    )
    for module in modules
]

filegroup(
    name = "mainline_modules",
    srcs = ["%s_apex_aab" % module[module.index(":") + 1:] for module in modules],
)
