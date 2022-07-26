# TODO: Introduce property owner
SyspropGenInfo = provider(fields = ["srcs"])

def _sysprop_library_impl(ctx):
    return [SyspropGenInfo(srcs = ctx.attr.srcs)]

# TODO: Add Java to the documentation once the rules/macros are created
# TODO(b/240463568): Implement API checks
sysprop_library = rule(
    implementation = _sysprop_library_impl,
    doc = """Defines a library of sysprop files which may be used across
    the platform from either c++ or Java code. a `sysprop_library` may be
    listed in the `dep` clause of `cc_sysprop_library_shared` or
    `cc_sysprop_library_static` targets. Java is not yet supported""",
    attrs = {
        "srcs": attr.label_list(
            allow_files = [".sysprop"],
            mandatory = True,
        ),
    },
    provides = [SyspropGenInfo],
)
