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

def _create_jarjar_action(ctx, input_jar, output_jar, jarjar_rules, jarjar_tool):
    args = ctx.actions.args()

    # TODO: b/146418363 - Enable Android specific jarjar transformer to drop compat annotations
    # for newly repackaged classes. Dropping @UnsupportedAppUsage on repackaged classes
    # avoids adding new hiddenapis after jarjar'ing.
    args.add("--jvm_flag=-DremoveAndroidCompatAnnotations=true")
    args.add_all(["process", jarjar_rules])
    args.add(input_jar)
    args.add(output_jar)
    ctx.actions.run(
        executable = jarjar_tool,
        inputs = [input_jar, jarjar_rules],
        outputs = [output_jar],
        arguments = [args],
        progress_message = "Running jarjar on {}".format(input_jar.short_path),
        mnemonic = "TransformJarJar",
    )

def _declare_output_jar(ctx, input_jar):
    is_header = False
    filename, extension = paths.split_extension(input_jar.short_path)
    if filename.endswith("-hjar"):
        is_header = True
        filename = filename[:-len("-hjar")]
    output_jar = ctx.actions.declare_file(
        paths.replace_extension(
            # should not use basename here. should use short_path to avoid JAR name collisions
            paths.basename(filename),
            "-jarjar" + ("-hjar" if is_header else "") + ".jar",
        ),
    )
    return output_jar

def _run_jarjar_on_jar_list(ctx, jar_list, jarjar_rules, jarjar_tool):
    jarjared_deps = []
    jarjared_jars = []
    for input_jar in jar_list:
        output_jar = _declare_output_jar(ctx, input_jar)
        _create_jarjar_action(ctx, input_jar, output_jar, jarjar_rules, jarjar_tool)
        jarjared_jars.append(output_jar)
        jarjared_deps.append(JavaInfo(
            output_jar = output_jar,
            compile_jar = output_jar,
        ))
    return jarjared_deps, jarjared_jars

def _separate_neverlink_jars(compile_jars, transitive_runtime_jars):
    neverlink_deps = []
    link_jars = []
    transitive_runtime_jars_map = {
        j.short_path: True
        for j in transitive_runtime_jars
    }
    for jar in compile_jars:
        jarname, _ = paths.split_extension(jar.short_path)
        hjar = jarname.removesuffix("-hjar") + ".jar"
        if jar in transitive_runtime_jars_map:
        #or hjar in transitive_runtime_jars_map:
        #TODO should hjars be linkjars or neverlink?
        # no they shouldn't be because if they were link they'd be the transitive runtime jars already
            link_jars.append(jar)
        else:
            neverlink_deps.append(JavaInfo(
                output_jar = jar,
                compile_jar = jar,
                neverlink = True,
            ))
    return neverlink_deps, link_jars

def run_jarjar(ctx, java_info, jarjar_rules, jarjar_tool):
    """run_jarjar applies jarjar to the input JavaInfo

    Args:
        java_info: a JavaInfo provider of the target to apply jarjar to
    """

    input_jar = java_info.java_outputs[0].class_jar
    output_jar = _declare_output_jar(ctx, input_jar)
    _create_jarjar_action(ctx, input_jar, output_jar, jarjar_rules, jarjar_tool)

    neverlink_compile_deps, compile_jars = _separate_neverlink_jars(
        java_info.compile_jars.to_list(),
        java_info.transitive_runtime_jars.to_list(),
    )

    print(java_info.transitive_compile_time_jars)
    print(java_info.compile_jars)
    print(compile_jars)
    print([
        j for d in neverlink_compile_deps
        for j in d.transitive_compile_time_jars.to_list()
    ])

    jarjared_compile_deps, jarjared_compile_jars = _run_jarjar_on_jar_list(
        ctx,
        #java_info.transitive_compile_time_jars.to_list(),
        #java_info.compile_jars.to_list(),
        compile_jars,
        jarjar_rules,
        jarjar_tool,
    )
    jarjared_runtime_deps, jarjared_runtime_jars = _run_jarjar_on_jar_list(
        ctx,
        java_info.transitive_runtime_jars.to_list(),
        jarjar_rules,
        jarjar_tool,
    )

    return JarjarInfo(
        java_info = JavaInfo(
            output_jar = output_jar,
            compile_jar = output_jar,
            deps = neverlink_compile_deps + jarjared_compile_deps,
            runtime_deps = jarjared_runtime_deps,
            # how should we handle exports properly?
            exports = jarjared_runtime_deps,
        ),
        default_info = DefaultInfo(
            files = depset(
                direct = [output_jar],
                transitive = [depset(
                    jarjared_runtime_jars +  # maybe unneeded
                    jarjared_compile_jars,
                )],
            ),
            runfiles = ctx.runfiles([output_jar] + jarjared_runtime_jars),
        ),
    )
