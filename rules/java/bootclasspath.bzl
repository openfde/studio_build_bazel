load(":java_system_modules.bzl", "SystemInfo")

def _bootclasspath_impl(ctx):
    compile_jars = lambda b: b[JavaInfo].compile_jars.to_list()
    return java_common.BootClassPathInfo(
        bootclasspath = [jar for b in ctx.attr.bootclasspath for jar in compile_jars(b)],
        system = ctx.attr.system[SystemInfo].system if ctx.attr.system else None,
        auxiliary = [jar for b in ctx.attr.auxiliary for jar in compile_jars(b)],
    )

bootclasspath = rule(
    implementation = _bootclasspath_impl,
    attrs = {
        "bootclasspath": attr.label_list(
            providers = [JavaInfo],
            doc = "The list of libraries to use as javac's --bootclasspath argument.",
        ),
        "system": attr.label(
            providers = [SystemInfo],
            doc = "The java_system_modules target to use as javac's --system argument.",
        ),
        "auxiliary": attr.label_list(
            providers = [JavaInfo],
            doc = "The list of libraries to include first in javac's --classpath.",
        ),
    },
    provides = [java_common.BootClassPathInfo],
    doc = """Provides BootClassPathInfo to a Java toolchain.

the java_common.BootClassPathInfo provider is used by a Java toolchain to
set javac's --bootclasspath and --system arguments. It can also optionally add
to the classpath before anything else gets added to it. This rule generates this
provider from a list of JavaInfo-providing targets for --bootclasspath and
--classpath, and from a single SystemInfo-providing target for --system.
""",
)
