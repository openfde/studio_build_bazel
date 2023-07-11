def _map_runfiles_inputs(rf):
    return [
        "-e",
        rf.short_path,
        "-f",
        rf.path,
    ]

def _test_suite_zip_impl(ctx):
    zip_output = ctx.outputs.out

    inputs = []
    args = ctx.actions.args()
    args.add_all(["-P", ctx.attr.name])

    for t in ctx.attr.tests:
        t_runfiles = t[DefaultInfo].default_runfiles.files.to_list()
        inputs.extend(t_runfiles)
        args.add_all(t_runfiles, map_each = _map_runfiles_inputs)

    args.add_all([
        # include directories
        "-d",
        # Instruct soong_zip to follow the symlinks
        "-symlinks=false",
        "-o",
        zip_output,
    ])

    ctx.actions.run(
        inputs = inputs,
        outputs = [zip_output],
        executable = ctx.file._soong_zip,
        arguments = [args],
    )

    return [
        DefaultInfo(
            files = depset([zip_output]),
        ),
    ]

test_suite_zip = rule(
    implementation = _test_suite_zip_impl,
    attrs = {
        "out": attr.output(mandatory = True),
        "tests": attr.label_list(),
        "_soong_zip": attr.label(default = "//build/soong/zip/cmd:soong_zip", cfg = "exec", allow_single_file = True),
    },
)
