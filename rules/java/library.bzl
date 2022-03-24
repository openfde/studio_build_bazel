"""Macro wrapping the java_library for bp2build. """

load(":jarjar.bzl", "jarjar_transform")

def java_library(
    name = "",
    javacopts = [],
    jarjar_rules = None,
    **kwargs):
    # Disable the error prone check of HashtableContains by default. See https://errorprone.info/bugpattern/HashtableContains
    # HashtableContains error is reported when compiling //external/bouncycastle:bouncycastle-bcpkix-unbundled
    opts = ["-Xep:HashtableContains:OFF"] + javacopts

    library_name = name

    if jarjar_rules:
        library_name = name + "_java_library"
        jarjar_transform(
            name = name,
            rulefile = jarjar_rules,
            jars = ":" + library_name,
        )

    native.java_library(library_name, javacopts = opts, **kwargs)
