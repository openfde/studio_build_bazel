# TODO: Introduce property owner
SyspropGenInfo = provider(fields = ["srcs"])

def _sysprop_library_impl(ctx):
    return [SyspropGenInfo(srcs = ctx.attr.srcs)]

# TODO: Add Java to the documentation once the rules/macros are created
# TODO(b/240463568): Implement API checks
sysprop_library = rule(
    implementation = _sysprop_library_impl,
    doc = """
          Wraps .sysprop sources for use in generation macros
          cc_sysprop_library_shared and cc_sysprop_library_static.
          """,
    attrs = {
        "srcs": attr.label_list(
            allow_files = [".sysprop"],
            mandatory = True,
        ),
        # TODO: "property_owner": attr.string(), # Not needed for V0 or V1
    },
    provides = [SyspropGenInfo],
)
