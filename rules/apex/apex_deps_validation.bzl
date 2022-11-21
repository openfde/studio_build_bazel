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

load("//build/bazel/rules:bp2build.bzl", "get_bp2build_generator_tag")

ApexDepsInfo = provider(
    "",
    fields = {
        "transitive_deps": "Labels of targets that are depended on by this APEX.",
    },
)

def _apex_dep_validation_aspect_impl(target, ctx):
    transitive_deps = []
    for a in dir(ctx.rule.attr):
        if a.startswith("_"):
            # Ignore private attributes
            continue
        value = getattr(ctx.rule.attr, a)
        vlist = value if type(value) == type([]) else [value]
        for item in vlist:
            if type(item) == "Target" and ApexDepsInfo in item:
                transitive_deps.append(item[ApexDepsInfo].transitive_deps)

    generator_module = get_bp2build_generator_tag(ctx.rule.attr.tags)
    if generator_module:
        direct_deps = [generator_module]
    else:
        direct_deps = []

    return ApexDepsInfo(
        transitive_deps = depset(
            direct = direct_deps,
            transitive = transitive_deps,
        ),
    )

_apex_dep_validation_aspect = aspect(
    doc = "",
    implementation = _apex_dep_validation_aspect_impl,
    attr_aspects = ["*"],
    apply_to_generating_rules = True,
)

def _apex_deps_validation_impl(ctx):
    transitive_deps = depset(
        direct = [],
        transitive = [d[ApexDepsInfo].transitive_deps for d in ctx.attr.deps],
    )

    apex_deps_file = ctx.actions.declare_file(ctx.label.name + ".current_deps")
    ctx.actions.write(apex_deps_file, "\n".join(transitive_deps.to_list()))

    validation_marker = ctx.actions.declare_file(ctx.label.name + ".allowed_deps")
    shell_command = """cat %s | awk -F "(" '{print $1}' | sort | comm -23 <(sort %s) -""" % (ctx.file._allowed_deps_manifest.path, apex_deps_file.path)
    ctx.actions.run_shell(
        inputs = [ctx.file._allowed_deps_manifest, apex_deps_file],
        outputs = [validation_marker],
        command = shell_command,
    )
    return [
        ApexDepsInfo(
            transitive_deps = transitive_deps,
        ),
        OutputGroupInfo(
            _validation = depset([validation_marker]),
        ),
    ]

apex_deps_validation = rule(
    _apex_deps_validation_impl,
    attrs = {
        "deps": attr.label_list(
            aspects = [_apex_dep_validation_aspect],
        ),
        "_allowed_deps_manifest": attr.label(
            allow_single_file = True,
            default = "//packages/modules/common/build:allowed_deps.txt",
        )
    }
)
