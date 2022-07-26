load("//build/bazel/rules:sysprop_library.bzl", "SyspropGenInfo", "sysprop_library")
load(":cc_library_shared.bzl", "cc_library_shared")
load(":cc_library_static.bzl", "cc_library_static")
load(":cc_library_common.bzl", "create_ccinfo_for_includes")
load("@bazel_skylib//lib:paths.bzl", "paths")

# TODO(b/240466571): Implement determination of exported includes
def _cc_sysprop_library_impl(ctx):
    outputs = []
    output_headers = []
    all_srcs = []
    [
        all_srcs.extend(src.files.to_list())
        for src in ctx.attr.dep[SyspropGenInfo].srcs
    ]
    for src_file in all_srcs:
        action_outputs = []
        args = ctx.actions.args()
        output_src_file = ctx.actions.declare_file(
            "sysprop/%s.cpp" % src_file.path,
        )
        action_outputs += [output_src_file]

        output_header_file = ctx.actions.declare_file(
            "sysprop/include/%s.h" % src_file.path,
        )
        action_outputs += [output_header_file]
        output_headers += [output_header_file]

        output_public_header_file = ctx.actions.declare_file(
            "sysprop/public/include/%s.h" % src_file.path,
        )
        action_outputs += [output_public_header_file]

        args.add("--header-dir", output_header_file.dirname)
        args.add("--public-header-dir", output_public_header_file.dirname)
        args.add("--source-dir", output_src_file.dirname)
        args.add(
            "--include-name",
            "%s.h" % src_file.basename,
        )
        args.add(src_file)
        ctx.actions.run(
            executable = ctx.executable._sysprop_cpp,
            arguments = [args],
            inputs = [src_file],
            outputs = action_outputs,
            mnemonic = "syspropcc",
            progress_message = "Generating sources from %s" % (
                src_file.short_path,
            ),
        )
        outputs += action_outputs
    return [
        DefaultInfo(files = depset(outputs)),
        create_ccinfo_for_includes(
            ctx = ctx,
            hdrs = output_headers,
            includes = ["sysprop/include"],
        ),
    ]

# Visible For Testing
cc_sysprop_library = rule(
    implementation = _cc_sysprop_library_impl,
    doc = """compilation of sysprop sources into cpp sources and headers""",
    attrs = {
        "dep": attr.label(
            providers = [SyspropGenInfo],
            mandatory = True,
        ),
        "_sysprop_cpp": attr.label(
            default = "//system/tools/sysprop:sysprop_cpp",
            executable = True,
            cfg = "exec",
        ),
    },
    provides = [CcInfo],
)

def _cc_sysprop_library_common(
        name,
        dep,
        suffix):
    sysprop_gen_name = name + "_sysprop_gen"
    cc_sysprop_library(
        name = sysprop_gen_name,
        dep = dep,
    )

    return sysprop_gen_name

def cc_sysprop_library_shared(
        name,
        dep,
        min_sdk_version = ""):
    sysprop_gen_name = _cc_sysprop_library_common(
        name,
        dep,
        "shared",
    )

    cc_library_shared(
        name = name,
        min_sdk_version = min_sdk_version,
        deps = [sysprop_gen_name],
    )

def cc_sysprop_library_static(
        name,
        dep,
        min_sdk_version = ""):
    sysprop_gen_name = _cc_sysprop_library_common(
        name,
        dep,
        "static",
    )
    cc_library_static(
        name = name,
        min_sdk_version = min_sdk_version,
        deps = [sysprop_gen_name],
    )
