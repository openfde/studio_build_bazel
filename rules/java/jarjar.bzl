"""
Copyright (C) 2021 The Android Open Source Project

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
"""

load("@bazel_skylib//lib:paths.bzl", "paths")

def _jarjar_transform_rule_impl(ctx):
    input_java_info = ctx.attr.jar[JavaInfo].transitive_runtime_time_jars.to_list()

    print(ctx.attr.jar[JavaInfo])

    files = []
    java_infos = []
    for jar in input_java_info:
        out_name = paths.join(ctx.label.name, paths.replace_extension(jar.short_path, "-jarjar.jar"))
        output_jar = ctx.actions.declare_file(out_name)
        files.append(output_jar)

        args = ctx.actions.args()
        # b/146418363 Enable Android specific jarjar transformer to drop compat annotations
        # for newly repackaged classes. Dropping @UnsupportedAppUsage on repackaged classes
        # avoids adding new hiddenapis after jarjar'ing.
        args.add("--jvm_flag=-DremoveAndroidCompatAnnotations=true")
        args.add_all(["process", ctx.file.rulefile])
        args.add_all([jar, output_jar])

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

    print(java_common.merge(java_infos))

    return [
#        DefaultInfo(
#            files = depset(direct = [], transitive = files),
#        ),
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
        "jar": attr.label(
            doc = "jar to transform with Jarjar",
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
