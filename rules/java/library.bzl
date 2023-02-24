"""Macro wrapping the java_library for bp2build. """

load(":sdk_transition.bzl", "sdk_transition")

def java_library(name = "", srcs = [], deps = [], javacopts = [], sdk_version = "", java_version = "", target_compatible_with = [], **kwargs):
    lib_name = name + "_private"
    java_library_sdk_transition(
        name = name,
        sdk_version = sdk_version,
        java_version = java_version,
        deps = lib_name,
        target_compatible_with = target_compatible_with,
    )

    #    Disable the error prone check of HashtableContains by default. See https://errorprone.info/bugpattern/HashtableContains
    #    HashtableContains error is reported when compiling //external/bouncycastle:bouncycastle-bcpkix-unbundled
    opts = ["-Xep:HashtableContains:OFF"] + javacopts

    native.java_library(
        name = lib_name,
        srcs = srcs,
        deps = deps,
        javacopts = opts,
        target_compatible_with = target_compatible_with,
        tags = ["manual"],
        **kwargs
    )

def _java_library_sdk_transition_impl(ctx):
    return [
        ctx.attr.deps[0][JavaInfo],
        ctx.attr.deps[0][InstrumentedFilesInfo],
        ctx.attr.deps[0][ProguardSpecProvider],
        ctx.attr.deps[0][OutputGroupInfo],
        ctx.attr.deps[0][DefaultInfo],
    ]

java_library_sdk_transition = rule(
    implementation = _java_library_sdk_transition_impl,
    attrs = {
        "deps": attr.label(
            cfg = sdk_transition,
            providers = [JavaInfo, InstrumentedFilesInfo, ProguardSpecProvider, OutputGroupInfo],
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
