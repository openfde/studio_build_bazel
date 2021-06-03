# Rule for synthetic targets generated during the build process.
# This rule should be used for libraries and similar that need to be imported
# into a Bazel environment.

def _soong_import(ctx):
    outputs = []

    # Files provided in the files attribute should be in a subdirectory
    # the name of the target since they are automatically installed by
    # the build process.
    expected_base_path = ctx.label.package + "/" + ctx.label.name
    for file in ctx.files.files:
        if not file.short_path.startswith(expected_base_path):
            fail("Files imported from Soong for this target should have base path", expected_base_path)

        output_file = ctx.actions.declare_file(file.basename)
        ctx.actions.symlink(output=output_file, target_file=file)
        outputs.append(output_file)

    return [DefaultInfo(files=depset(outputs))]

soong_import = rule(
    _soong_import,
    attrs = {
        "files": attr.label_list(allow_files = True)
    },
)