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

def get_jar_pairs_from_java_info(java_info):
    #target_java_info = target[JavaInfo]
    #transitive_runtime_jars = target_java_info.transitive_runtime_jars.to_list()
    #transitive_runtime_jar_paths = {j.short_path: j for j in transitive_runtime_jars}
    #transitive_compile_jar_paths = {j.short_path: j for j in target_java_info.transitive_compile_time_jars.to_list()}
    #transitive_runtime_jar_path_to_compile_jar = {
    #    full_jar_path: j
    #    for j in transitive_compile_jar_paths.values()
    #    for full_jar_path in [_compile_jar_path_to_full_jar_path(j.short_path)]
    #    if full_jar_path in transitive_runtime_jar_paths
    #}

    return [
        (
            java_info.runtime_output_jars[0] if len(java_info.runtime_output_jars) else None,
            java_info.compile_jars.to_list()[0],
        ),
    ]

def _runtime_compile_time_jar_mapping_aspect_impl(target, ctx):
    deps = []
    for attr in _ATTRS:
        if type(getattr(ctx.rule.attr, attr, None)) == "list":
            deps.extend(getattr(ctx.rule.attr, attr))

    direct_jar_mapping = get_jar_pairs_from_java_info(target[JavaInfo])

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
