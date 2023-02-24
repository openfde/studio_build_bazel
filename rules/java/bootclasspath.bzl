load(":java_system_modules.bzl", "SystemInfo")

def _bootclasspath_impl(ctx):
    return java_common.BootClassPathInfo(
        bootclasspath = [jar for b in ctx.attr.bootclasspath for jar in b[JavaInfo].compile_jars.to_list()],
        system = ctx.attr.system[SystemInfo].system if ctx.attr.system else None,
        auxiliary = [jar for b in ctx.attr.auxiliary for jar in b[JavaInfo].compile_jars.to_list()],
    )

bootclasspath = rule(
    implementation = _bootclasspath_impl,
    attrs = {
        "bootclasspath": attr.label_list(
            providers = [JavaInfo],
        ),
        "system": attr.label(
            providers = [SystemInfo],
        ),
        "auxiliary": attr.label_list(
            providers = [JavaInfo],
        ),
    },
    provides = [java_common.BootClassPathInfo],
)
