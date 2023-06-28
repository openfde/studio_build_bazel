load("@bazel_skylib//lib:paths.bzl", "paths")
load("@bazel_skylib//rules:common_settings.bzl", "BuildSettingInfo")

def _impl(ctx):
    file = ctx.attr.file
    device_name = ctx.attr._device_name[BuildSettingInfo].value
    file = file.replace("$(DeviceName)", device_name)

    if paths.normalize(file) != file:
        fail("file path must be normalized: " + file)
    if file.startswith("/") or file.startswith("../"):
        fail("file path must not start with / or ../: " + file)

    data = {"File": file}
    if ctx.attr.implicit_deps:
        data["Implicit_deps"] = [d.replace("$(DeviceName)", device_name) for d in ctx.attr.implicit_deps]

    device_name = ctx.attr._device_name[BuildSettingInfo].value

    out = ctx.actions.declare_symlink(ctx.label.name)
    ctx.actions.symlink(
        output = out,
        # the bazel_sandwich: prefix signals to the mixed build handler to treat this specially
        target_path = "bazel_sandwich:" + json.encode(data),
    )
    return [
        DefaultInfo(files = depset([out])),
    ]

_bazel_sandwich_imported_file = rule(
    implementation = _impl,
    attrs = {
        "file": attr.string(
            mandatory = True,
            doc = "The path relative to the root of the output dir to import. In this attribute, " +
                  "$(DeviceName) will be replaced with the device name product variable.",
        ),
        "implicit_deps": attr.string_list(
            doc = "Paths to other make-generated files to use as implicit deps. This is useful " +
                  "when you want to import a folder to bazel, you can add an implicit dep on a " +
                  "stamp file that depends on all contents of the foler. In this attribute, " +
                  "$(DeviceName) will be replaced with the device name product variable.",
        ),
        "_device_name": attr.label(
            default = "//build/bazel/product_config:device_name",
        ),
    },
)

def bazel_sandwich_imported_file(target_compatible_with = [], **kwargs):
    _bazel_sandwich_imported_file(
        target_compatible_with = ["//build/bazel/platforms:mixed_builds"] + target_compatible_with,
        **kwargs
    )
