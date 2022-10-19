load("@bazel_skylib//rules:common_settings.bzl", "BuildSettingInfo")

def _impl(ctx):
    out = ctx.actions.declare_file("out.txt")
    value = ctx.attr.build_setting[BuildSettingInfo].value
    ctx.actions.write(out, str(value))
    return DefaultInfo(files = depset([out]))

write_build_setting_to_file = rule(
    implementation = _impl,
    attrs = {
        "build_setting": attr.label(),
    },
)
