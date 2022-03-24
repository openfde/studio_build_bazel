load("@bazel_skylib//lib:paths.bzl", "paths")

def _jarjar_transform_rule_impl(ctx):
    input_jars = ctx.attr.jars[JavaInfo].transitive_runtime_jars.to_list()

    java_infos = []
    for jar in input_jars:
        out_name = paths.join(ctx.label.name, paths.replace_extension(jar.short_path, "-jarjar.jar"))
        output_jar = ctx.actions.declare_file(out_name)

        args = ctx.actions.args()
        args.add("--jvm_flag=-DremoveAndroidCompatAnnotations=true")
        args.add_all(["process", ctx.file.rulefile])
        args.add_all([jar, output_jar])

        resv = ctx.resolve_command(
            command="run --jvmopt='-Darg1=true' //external/jarjar:jarjar-binary",
        )
        print(resv)

        ctx.actions.run(
            executable = ctx.executable._jarjar,
            inputs = [jar, ctx.file.rulefile],
            outputs = [output_jar],
            arguments = [args],
            mnemonic = "TransformJarJar",
        )

        ijar = java_common.run_ijar(
            ctx.actions,
            jar=output_jar,
            target_label=None,
            java_toolchain=ctx.toolchains["@bazel_tools//tools/jdk:toolchain_type"].java,
        )

        java_infos.append(
            JavaInfo(
                output_jar = output_jar,
                compile_jar = ijar,
            )
        )

    return [
        java_common.merge(java_infos)
    ]

jarjar_transform = rule(
    implementation = _jarjar_transform_rule_impl,
    attrs = {
        "rulefile": attr.label(
            doc = "file containing Jarjar rules",
            mandatory = True,
            allow_single_file = True,
        ),
        "jars": attr.label(
            doc = "jars to transform with Jarjar",
            mandatory = True,
            providers = [JavaInfo]
        ),
        "_jarjar": attr.label(
            default = Label("//external/jarjar:jarjar-binary"),
            executable = True,
            cfg = "exec",
        ),
    },
    toolchains = ["@bazel_tools//tools/jdk:toolchain_type"],
    provides = [JavaInfo],
)
