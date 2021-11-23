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

    native.sh_binary(
        name = name,
        srcs = srcs,
        **kwargs
    )

    _sh_binary_combiner(
        name = name + "_apex",
        srcs = srcs,
        sub_dir = sub_dir,
        filename = filename,
        deps = [name],
    )

def _sh_binary_combiner_impl(ctx):
    return [
        ShBinaryInfo(
            srcs = ctx.files.srcs,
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
        "deps": attr.label_list(),
    },
)
