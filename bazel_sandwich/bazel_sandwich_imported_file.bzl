load("@bazel_skylib//lib:paths.bzl", "paths")

BazelSandwichImportedFileInfo = provider(
    fields = {
        "files": "TODO"
    },
)

def _impl(ctx):
    file = ctx.attr.file
    if paths.normalize(file) != file:
        fail("file path must be normalized: " + file)
    if file.startswith('/') or file.startswith('../'):
        fail("file path must not start with / or ../: " + file)

    out = ctx.actions.declare_symlink(ctx.label.name)
    ctx.actions.symlink(
        output = out,
        # The symlinks will be created at this path, so add an appropriate number of ../'s to get
        # back to the root of the out dir:
        # out/bazel/output/execroot/__main__/bazel-out/mixed_builds_product-userdebug-opt-ST-9ad93a6b0760/bin/build/bazel/bazel_sandwich/file
        target_path = "{OUT_DIR}/" + file
    )
    return [
        DefaultInfo(files = depset([out]))
    ]

bazel_sandwich_imported_file = rule(
    implementation = _impl,
    attrs = {
        "file": attr.string(
            mandatory = True,
            doc = "The path relative to the root of the output dir to import",
        ),
    },
)
