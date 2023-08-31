# Copyright (C) 2023 The  Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http:#www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

load("//build/bazel/rules:common.bzl", "get_dep_targets")

RuntimeCompileTimeJarMappingInfo = provider("Compile_jarInfo", fields = {
    "transitive_runtime_compile_time_jar_mapping": "a depset of tuples of (implementation jar, compile jar) of compile_jar libraries",
})

_ATTRS = ["deps", "exports", "runtime_deps"]

def build_jar_mappings(runtime_compile_time_jar_pairs):
    """build_jar_mappings turns an associative array of pairs of JARs into two dicts keyed on either the first or second element of the pair

    Args:
        runtime_compile_time_jar_pairs (list[(File, File)]): a list of pairs of corresponding runtime and compile time jars
    Returns:
        (dict[str, File], dict[str, File]): two dicts, one keyed on runtime jar paths, the other keyed on compile jar paths
    """
    transitive_runtime_to_compile_time_jar_mapping = {}
    transitive_compile_time_to_runtime_jar_mapping = {}
    for (runtime_jar, compile_time_jar) in runtime_compile_time_jar_pairs:
        if runtime_jar:
            existing_jar = transitive_runtime_to_compile_time_jar_mapping.get(runtime_jar.short_path, None)
            if compile_time_jar and existing_jar and existing_jar != compile_time_jar:
                fail(
                    ("runtime jar (%s) is being added twice in transitive_runtime_to_compile_time_jar_mapping: " +
                     "current value (%s), new value (%s)") % (
                        runtime_jar,
                        existing_jar,
                        compile_time_jar,
                    ),
                )
            elif not existing_jar and compile_time_jar:
                transitive_runtime_to_compile_time_jar_mapping[runtime_jar.short_path] = compile_time_jar
        if compile_time_jar:
            existing_jar = transitive_compile_time_to_runtime_jar_mapping.get(compile_time_jar.short_path, None)
            if runtime_jar and existing_jar and existing_jar != runtime_jar:
                fail(
                    ("compile jar (%s) is being added twice in transitive_compile_time_to_runtime_jar_mapping: " +
                     "current value (%s), new value (%s)") % (
                        compile_time_jar,
                        existing_jar,
                        runtime_jar,
                    ),
                )
            elif not existing_jar and runtime_jar:
                transitive_compile_time_to_runtime_jar_mapping[compile_time_jar.short_path] = runtime_jar

    return transitive_runtime_to_compile_time_jar_mapping, transitive_compile_time_to_runtime_jar_mapping

def get_jar_pairs_from_java_info(ctx, java_info):
    """get_jar_pairs_from_java_info extracts corresponding runtime and compile time JARs

    Returns:
        list[(File, File)]: a list of pairs of (runtime JAR, compile time JAR)
    """
    runtime_jars = java_info.runtime_output_jars
    compile_jars = java_info.compile_jars.to_list()

    jar_pairs = []
    for i in range(max(len(runtime_jars), len(compile_jars))):
        runtime_jar = None
        compile_jar = None
        if len(runtime_jars) > i:
            runtime_jar = runtime_jars[i]
        if len(compile_jars) > i:
            compile_jar = compile_jars[i]
        jar_pairs.append((runtime_jar, compile_jar))

    return jar_pairs

def _runtime_compile_time_jar_mapping_aspect_impl(target, ctx):
    deps = []
    for attr in _ATTRS:
        if type(getattr(ctx.rule.attr, attr, None)) == "list":
            deps.extend(getattr(ctx.rule.attr, attr))

    direct_jar_mapping = get_jar_pairs_from_java_info(ctx, target[JavaInfo])

    transitive_runtime_compile_time_jar_mappings = []
    for attr, attr_targets in get_dep_targets(
        ctx.rule.attr,
        predicate = lambda target: RuntimeCompileTimeJarMappingInfo in target,
    ).items():
        if attr not in _ATTRS:
            continue
        for target in attr_targets:
            transitive_runtime_compile_time_jar_mappings.append(
                target[RuntimeCompileTimeJarMappingInfo].transitive_runtime_compile_time_jar_mapping,
            )

    return [
        RuntimeCompileTimeJarMappingInfo(
            transitive_runtime_compile_time_jar_mapping = depset(
                direct = direct_jar_mapping,
                transitive = transitive_runtime_compile_time_jar_mappings,
            ),
        ),
    ]

runtime_compile_time_jar_mapping_aspect = aspect(
    implementation = _runtime_compile_time_jar_mapping_aspect_impl,
    attr_aspects = _ATTRS,
    required_providers = [JavaInfo],
    provides = [RuntimeCompileTimeJarMappingInfo],
)
