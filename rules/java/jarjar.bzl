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
    output_jar = ctx.actions.declare_file(paths.join(
        ctx.label.name,
        paths.replace_extension(filename, "-jarjar.jar"),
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

def run_jarjar(ctx, jarjar_rules, jarjar_tool, target_java_info, deps, exports, transitive_runtime_jar_path_to_compile_jar_mapping, transitive_compile_jar_path_to_runtime_jar_mapping):
    """run_jarjar applies jarjar to the input JavaInfo

    Args:
        jarjar_rules (File): the jarjar rules to pass to the jarjar binary
        jarjar_tool: the jarjar executable
        target_java_info (JavaInfo): the JavaInfo provider of the target to apply jarjar to
        deps ([JavaInfo]): the JavaInfo providers of targets in the deps attribute of the target
        exports ([JavaInfo]): the JavaInfo providers of targets in the exports attribute of the target
        transitive_runtime_jar_path_to_compile_jar_mapping (dict[str, File]): map from the File.short_path of transtive runtime jars to their corresponding compile time jar
        transitive_compile_jar_path_to_runtime_jar_mapping (dict[str, File]): map from the File.short_path of transitive compile time jars to their corresponding runtime jar
    """

    if len(target_java_info.java_outputs) == 0:
        fail("no output jar in target java_info")
    if len(target_java_info.java_outputs) > 1:
        # TODO: b/ - this isn't necessarily an error, but it's unclear if this should be supported
        fail("more than one java_output is not supported")
    if len(target_java_info.compile_jars.to_list()) < 1:
        # this isn't necessarily an error, but Soong always runs jarjar on the header jar, and we don't
        # want to add the addtional action of creating a header jar unless it's found to be necessary
        fail("a compile jar is necessary to run jarjar and none was found in the target's java_info")

    target_input_jar = target_java_info.java_outputs[0].class_jar
    target_input_compile_jar = target_java_info.compile_jars.to_list()[0]
    target_output_jar = _create_jarjar_action(ctx, target_input_jar, jarjar_rules, jarjar_tool)
    target_output_compile_jar = _create_jarjar_action(ctx, target_input_compile_jar, jarjar_rules, jarjar_tool)

    transitive_runtime_jars = target_java_info.transitive_runtime_jars.to_list()
    transitive_runtime_jar_paths = {j.short_path: j for j in transitive_runtime_jars}
    transitive_compile_jar_paths = {j.short_path: j for j in target_java_info.transitive_compile_time_jars.to_list()}

    transitive_neverlink_deps = []
    for jar in transitive_compile_jar_paths:
        if jar in transitive_compile_jar_path_to_runtime_jar_mapping:
            runtime_jar = transitive_compile_jar_path_to_runtime_jar_mapping[jar]
            if runtime_jar and runtime_jar not in transitive_runtime_jars:
                transitive_neverlink_deps.append(runtime_jar.short_path)
        else:
            # this shouldn't happen, so error in case it does
            fail(
                "the transitive_compile_jar_path_to_runtime_jar_mapping is incomplete:" +
                " there is a compile jar (%s) that has no corresponding runtime jar path" % (jar),
            )

    paths_for_compile_jars_in_exports = {
        jar.short_path: jar
        for java_info in exports
        for jar in java_info.compile_jars.to_list()
    }
    paths_for_compile_jars_in_deps = {
        jar.short_path: jar
        for java_info in deps
        for jar in java_info.compile_jars.to_list()
    }
    target_has_nonempty_deps = len(paths_for_compile_jars_in_deps) > 0

    jarjared_export_deps = []
    for export_compile_time_jar_path in paths_for_compile_jars_in_exports:
        export_full_jar = transitive_compile_jar_path_to_runtime_jar_mapping.get(export_compile_time_jar_path, None)
        if not export_full_jar:
            # this shouldn't happen, so error in case it does
            fail(
                "the transitive_compile_jar_path_to_runtime_jar_mapping is incomplete:" +
                " there is a compile jar (%s) that has no corresponding runtime jar path" % (jar),
            )
        export_full_jar_path = export_full_jar.short_path
        if target_has_nonempty_deps and export_compile_time_jar_path not in paths_for_compile_jars_in_deps:
            fail("if jarjar_rules are set and any deps exist, then all exported JARs must be in deps")

        if export_full_jar_path not in transitive_neverlink_deps:
            jarjared_jar = _create_jarjar_action(
                ctx,
                transitive_runtime_jar_paths[export_full_jar_path],
                jarjar_rules,
                jarjar_tool,
            )
            jarjared_compile_jar = _create_jarjar_action(
                ctx,
                paths_for_compile_jars_in_exports[export_compile_time_jar_path],
                jarjar_rules,
                jarjar_tool,
            )
            jarjared_export_deps.append(JavaInfo(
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
        if input_jar == target_input_jar:
            # we've already run jarjar on the target jar
            continue
        if input_jar.short_path in paths_for_compile_jars_in_exports:
            # we've already run jarjar on these jars in the previous section
            continue
        if input_jar.short_path not in transitive_runtime_jar_path_to_compile_jar_mapping:
            # this isn't necessarily true, but Soong always runs jarjar on the header jar, and we don't
            # want to add the addtional action of creating a header jar unless it's found to be necessary
            fail("a compile jar is necessary to run jarjar and none was found that corresponds to %s; available compile jars: %s\n" % (
                input_jar.short_path,
                "\n\t".join(transitive_compile_jar_paths),
            ))

        jarjared_jar = _create_jarjar_action(ctx, input_jar, jarjar_rules, jarjar_tool)
        jarjared_compile_jar = _create_jarjar_action(
            ctx,
            transitive_runtime_jar_path_to_compile_jar_mapping[input_jar.short_path],
            jarjar_rules,
            jarjar_tool,
        )
        jarjared_runtime_deps.append(JavaInfo(
            output_jar = jarjared_jar,
            compile_jar = jarjared_compile_jar,
        ))

    return JavaInfo(
        output_jar = target_output_jar,
        compile_jar = target_output_compile_jar,
        runtime_deps = jarjared_runtime_deps,
        exports = jarjared_export_deps,
        neverlink = target_java_info._neverlink,
    )
