"""Macro wrapping the java_import for bp2build. """

load(":sdk_transition.bzl", "sdk_transition")

def java_import(name = "", jars = [], deps = [], sdk_version = "", java_version = "", target_compatible_with = [], **kwargs):
    lib_name = name + "_private"
    java_import_sdk_transition(
        name = name,
        sdk_version = sdk_version,
        java_version = java_version,
        deps = lib_name,
        target_compatible_with = target_compatible_with,
    )

    native.java_import(name = lib_name, jars = jars, deps = deps, target_compatible_with = target_compatible_with, tags = ["manual"], **kwargs)

def _java_import_sdk_transition_impl(ctx):
    return [ctx.attr.deps[0][JavaInfo], ctx.attr.deps[0][DefaultInfo]]

java_import_sdk_transition = rule(
    implementation = _java_import_sdk_transition_impl,
    attrs = {
        "deps": attr.label(
            cfg = sdk_transition,
            providers = [JavaInfo],
        ),
        "java_version": attr.string(
            default = "",
        ),
        "sdk_version": attr.string(
            default = "",
        ),
        "_allowlist_function_transition": attr.label(
            default = "@bazel_tools//tools/allowlists/function_transition_allowlist",
        ),
    },
    provides = [JavaInfo],
)
