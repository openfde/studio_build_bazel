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

JarjarInfo = provider("JarjarInfo", fields = {
    "java_info": "a JavaInfo provider constructed from the jarjar-ed inputs",
    "default_info": "a DefaultInfo provider containing the generated JARs",
})

def _create_jarjar_action(ctx, input_jar, output_jar, jarjar_rules):
    args = ctx.actions.args()

    # TODO: b/146418363 - Enable Android specific jarjar transformer to drop compat annotations
    # for newly repackaged classes. Dropping @UnsupportedAppUsage on repackaged classes
    # avoids adding new hiddenapis after jarjar'ing.
    args.add("--jvm_flag=-DremoveAndroidCompatAnnotations=true")
    args.add_all(["process", jarjar_rules])
    args.add(input_jar)
    args.add(output_jar)
    ctx.actions.run(
        executable = ctx.executable.jarjar_tool,
        inputs = [input_jar, ctx.file.jarjar_rules],
        outputs = [output_jar],
        arguments = [args],
        progress_message = "Running jarjar on {}".format(input_jar.short_path),
        mnemonic = "TransformJarJar",
    )

def run_jarjar(ctx, java_info):
    """run_jarjar applies jarjar to the input JavaInfo

    Args:
        java_info: a JavaInfo provider of the target to apply jarjar to
    """

    input_jar = java_info.java_outputs[0].class_jar
    output_jar = ctx.actions.declare_file(paths.basename(input_jar.short_path) + "-jarjar.jar")
    _create_jarjar_action(ctx, input_jar, output_jar, ctx.file.jarjar_rules)

    jarjared_compile_deps = []
    jarjared_compile_jars = []
    for input_jar in java_info.transitive_compile_time_jars.to_list():
        output_jar = ctx.actions.declare_file(paths.basename(input_jar.short_path) + "-jarjar.jar")
        _create_jarjar_action(ctx, input_jar, output_jar, ctx.file.jarjar_rules)
        jarjared_compile_jars.append(output_jar)
        jarjared_compile_deps.append(JavaInfo(
            output_jar = output_jar,
            compile_jar = None,
        ))

    jarjared_runtime_deps = []
    jarjared_runtime_jars = []
    for input_jar in java_info.transitive_runtime_jars.to_list():
        output_jar = ctx.actions.declare_file(paths.basename(input_jar.short_path) + "-jarjar.jar")
        _create_jarjar_action(ctx, input_jar, output_jar, ctx.file.jarjar_rules)
        jarjared_runtime_jars.append(output_jar)
        jarjared_runtime_deps.append(JavaInfo(
            output_jar = output_jar,
            compile_jar = output_jar,
        ))

    return JarjarInfo(
        java_info = JavaInfo(
            output_jar = output_jar,
            compile_jar = output_jar,
            deps = jarjared_compile_deps,
            runtime_deps = jarjared_runtime_deps,
            exports = jarjared_runtime_deps + jarjared_compile_deps,
        ),
        default_info = DefaultInfo(
            files = depset(
                direct = [output_jar],
                transitive = [depset(
                    jarjared_runtime_jars +  # maybe unneeded
                    jarjared_compile_jars,
                )],
            ),
            runfiles = ctx.runfiles([output_jar] + jarjared_runtime_jars + jarjared_compile_jars),
        ),
    )
