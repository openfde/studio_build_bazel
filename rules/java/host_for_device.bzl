def _host_for_device_impl(ctx):
    return [ctx.attr.deps[0][JavaInfo], ctx.attr.deps[0][DefaultInfo]]

java_host_for_device = rule(
    implementation = _host_for_device_impl,
    attrs = {
        "deps": attr.label_list(
            cfg = "exec",
            providers = [JavaInfo],
        ),
    },
)
