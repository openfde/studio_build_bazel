"""
Copyright (C) 2023 The Android Open Source Project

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

def _jarjar_java_library_rule_impl(ctx):
    if len(ctx.attr.deps) != 1:
        fail("must be 1")

    input_jars = []
    for lib in ctx.attr.deps:
        input_jars.extend(lib[JavaInfo].transitive_runtime_jars.to_list())
    for lib in ctx.attr.exports:
        input_jars.extend(lib[JavaInfo].transitive_runtime_jars.to_list())

    output_jars = []
    for input_jar in input_jars:
        output_jar = ctx.actions.declare_file(paths.basename(input_jar.short_path) + "-jarjar.jar")
        output_jars.append(output_jar)
        args = ctx.actions.args()

        # TODO: b/146418363 - Enable Android specific jarjar transformer to drop compat annotations
        # for newly repackaged classes. Dropping @UnsupportedAppUsage on repackaged classes
        # avoids adding new hiddenapis after jarjar'ing.
        args.add("--jvm_flag=-DremoveAndroidCompatAnnotations=true")
        args.add_all(["process", ctx.file.jarjar_rules])
        args.add(input_jar)
        args.add(output_jar)
        ctx.actions.run(
            executable = ctx.executable._jarjar,
            inputs = [input_jar, ctx.file.jarjar_rules],
            outputs = [output_jar],
            arguments = [args],
            progress_message = "Running jarjar on {}".format(input_jar.short_path),
            mnemonic = "TransformJarJar",
        )

    return [
        DefaultInfo(
            files = depset(output_jars),
        ),
    ]

jarjar_java_library = rule(
    implementation = _jarjar_java_library_rule_impl,
    attrs = {
        "deps": attr.label_list(
            providers = [JavaInfo],
        ),
        "exports": attr.label_list(
            providers = [JavaInfo],
        ),
        "jarjar_rules": attr.label(
            allow_single_file = True,
            mandatory = True,
        ),
        "_jarjar": attr.label(
            allow_files = True,
            executable = True,
            cfg = "exec",
            default = Label("//external/jarjar:jarjar-binary"),
        ),
    },
)
