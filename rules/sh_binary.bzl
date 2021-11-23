ShBinaryInfo = provider(
    "Info needed for sh_binary modules",
    fields = {
        "srcs": "Source files of this sh binary",
        "sub_dir": "Optional subdirectory to install into",
        "filename": "Optional name for the installed file",
    },
)

def sh_binary(
        name,
        srcs,
        sub_dir = None,
        filename = None,
        **kwargs):
    "Bazel macro to correspond with the sh_binary Soong module."

    internal_name = name + "_internal"
    native.sh_binary(
        name = internal_name,
        srcs = srcs,
        **kwargs
    )

    _sh_binary_combiner(
        name = name,
        srcs = srcs,
        sub_dir = sub_dir,
        filename = filename,
        dep = internal_name,
    )

def _sh_binary_combiner_impl(ctx):
    dep = ctx.attr.dep[DefaultInfo]
    output = ctx.actions.declare_file(ctx.label.name)
    ctx.actions.symlink(
        output = output,
        target_file = dep.files_to_run.executable,
        is_executable = True,
    )

    #ctx.actions.run_shell(
    #    outputs = [output],
    #    command = "cp %s %s" % (dep.files_to_run.executable.path, output.path),
    #)
    return [
        DefaultInfo(
            files = dep.files,
            runfiles = ctx.runfiles().merge(dep.data_runfiles).merge(dep.default_runfiles),
            executable = output,
        ),
        ShBinaryInfo(
            sub_dir = ctx.attr.sub_dir,
            filename = ctx.attr.filename,
        ),
    ]

_sh_binary_combiner = rule(
    implementation = _sh_binary_combiner_impl,
    attrs = {
        "srcs": attr.label_list(mandatory = True, allow_files = True),
        "sub_dir": attr.string(),
        "filename": attr.string(),
        "dep": attr.label(),
    },
    provides = [DefaultInfo, ShBinaryInfo],
    executable = True,
)
