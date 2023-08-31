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

def _create_jarjar_action(ctx, input_jar, jarjar_rules, jarjar_tool):
    filename, _ = paths.split_extension(input_jar.short_path)
    extension = "-jarjar"
    if filename.endswith("-hjar"):
        filename = filename.removesuffix("-hjar")
        extension += "-hjar"
    elif filename.endswith("-ijar"):
        filename = filename.removesuffix("-ijar")
        extension += "-ijar"
    extension += ".jar"

    output_jar = ctx.actions.declare_file(paths.join(
        ctx.label.name,
        paths.replace_extension(filename, extension),
    ))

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

    return output_jar

def _apply_jarjar_to_java_info(ctx, jarjar_rules, jarjar_tool, java_info):
    # java_info.java_outputs is a list with the target JavaOutputInfo
    # as the only element
    # https://github.com/bazelbuild/bazel/blob/85b1f10cf3e3e3a926304b50460fbf5b007b208b/src/main/starlark/builtins_bzl/common/java/java_info.bzl#L556
    if len(java_info.java_outputs) == 0:
        fail("no output JAR in java_info")
    target_input_jar = java_info.java_outputs[0].class_jar
    target_output_jar = _create_jarjar_action(ctx, target_input_jar, jarjar_rules, jarjar_tool)

    target_output_compile_jar = None
    target_compile_jars = java_info.compile_jars.to_list()
    if len(target_compile_jars) > 0:
        # java_info.compile_jars is "preorder", so the target JAR is first
        # https://github.com/bazelbuild/bazel/blob/85b1f10cf3e3e3a926304b50460fbf5b007b208b/src/main/starlark/builtins_bzl/common/java/java_info.bzl#L572
        target_compile_jar = target_compile_jars[0]
        target_output_compile_jar = _create_jarjar_action(ctx, target_compile_jar, jarjar_rules, jarjar_tool)
    else:
        target_output_compile_jar = java_common.run_ijar(
            ctx.actions,
            jar = target_output_jar,
            target_label = ctx.label,
            java_toolchain = ctx.toolchains["@bazel_tools//tools/jdk:toolchain_type"].java,
        )

    return target_output_jar, target_output_compile_jar

def _compile_jar_path_to_full_jar_path(compile_jar_path):
    # this heuristic is errorprone if filenames do not follow the pattern
    # but anything created with rules_java should follow this pattern
    return compile_jar_path.replace("-hjar", "", -1).replace("-ijar", "", -1)

def run_jarjar(ctx, java_info, jarjar_rules, jarjar_tool):
    """run_jarjar applies jarjar to the input JavaInfo

    Args:
        java_info: a JavaInfo provider of the target to apply jarjar to
    """

    target_output_jar, target_output_compile_jar = _apply_jarjar_to_java_info(ctx, jarjar_rules, jarjar_tool, java_info)

    transitive_runtime_jars = java_info.transitive_runtime_jars.to_list()
    transitive_runtime_jar_paths = {j.short_path: j for j in transitive_runtime_jars}
    transitive_compile_jar_paths = {j.short_path: j for j in java_info.transitive_compile_time_jars.to_list()}
    transitive_runtime_jar_path_to_compile_jar = {
        full_jar_path: j
        for j in transitive_compile_jar_paths.values()
        for full_jar_path in [_compile_jar_path_to_full_jar_path(j.short_path)]
        if full_jar_path in transitive_runtime_jar_paths
    }

    target_compile_jars = java_info.compile_jars.to_list()
    export_compile_time_jar_paths = {}
    if len(target_compile_jars) > 1:
        export_compile_time_jar_paths = {jar.short_path: jar for jar in target_compile_jars[1:]}

    compilation_classpath_jar_paths = {j.short_path: j for j in java_info.compilation_info.compilation_classpath.to_list()}
    has_nonempty_deps = len(compilation_classpath_jar_paths) > 0

    export_deps = []
    for export_compile_time_jar_path in export_compile_time_jar_paths:
        export_full_jar_path = _compile_jar_path_to_full_jar_path(export_compile_time_jar_path)
        if has_nonempty_deps and export_compile_time_jar_path not in compilation_classpath_jar_paths:
            fail("if jarjar_rules are set and any deps exist, then all exported JARs must be in deps")

        if export_full_jar_path in transitive_runtime_jar_paths:
            jarjared_jar, jarjared_compile_jar = _apply_jarjar_to_java_info(
                ctx,
                jarjar_rules = jarjar_rules,
                jarjar_tool = jarjar_tool,
                java_info = JavaInfo(
                    output_jar = transitive_runtime_jar_paths[export_full_jar_path],
                    compile_jar = export_compile_time_jar_paths[export_compile_time_jar_path],
                ),
            )
            export_deps.append(JavaInfo(
                output_jar = jarjared_jar,
                compile_jar = jarjared_compile_jar,
            ))
        else:
            # This JAR is neverlink. We shouldn't run jarjar on a neverlink target since it is
            # expected that neverlink JARs are provided via some other mechanism. On the other
            # hand, it's not clear whether we should export the unmodified JAR, so this is an
            # error for now.
            fail("cannot export a neverlink target when jarjar_rules are set")

    jarjared_runtime_deps = []
    for input_jar in transitive_runtime_jars:
        if input_jar == java_info.java_outputs[0].class_jar:
            continue
        if input_jar.short_path in export_compile_time_jar_paths:
            continue
        jarjared_jar, jarjared_compile_jar = _apply_jarjar_to_java_info(
            ctx,
            jarjar_rules = jarjar_rules,
            jarjar_tool = jarjar_tool,
            java_info = JavaInfo(
                output_jar = input_jar,
                compile_jar = transitive_runtime_jar_path_to_compile_jar.get(
                    input_jar.short_path,
                    None,
                ),
            ),
        )
        jarjared_runtime_deps.append(JavaInfo(
            output_jar = jarjared_jar,
            compile_jar = jarjared_compile_jar,
        ))

    jarjared_runtime_jars = [
        dep.java_outputs[0].class_jar
        for dep in jarjared_runtime_deps
    ]

    return JarjarInfo(
        java_info = JavaInfo(
            output_jar = target_output_jar,
            compile_jar = target_output_compile_jar,
            runtime_deps = jarjared_runtime_deps,
            exports = export_deps,
            neverlink = java_info._neverlink,
        ),
        default_info = DefaultInfo(
            files = depset(
                direct = [target_output_jar],
                transitive = [depset(jarjared_runtime_jars)],
            ),
            runfiles = ctx.runfiles([target_output_jar] + jarjared_runtime_jars),
        ),
    )
