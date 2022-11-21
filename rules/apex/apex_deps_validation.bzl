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

load("@bazel_skylib//rules:common_settings.bzl", "BuildSettingInfo")
load(":apex.bzl", "ApexInfo")
load(":apex_available.bzl", "ApexAvailableInfo")
load("//build/bazel/rules:bp2build.bzl", "get_bp2build_generator_tag")
load("//build/bazel/rules:prebuilt_file.bzl", "PrebuiltFileInfo")
load(":apex_key.bzl", "ApexKeyInfo")
load("//build/bazel/rules/android:android_app_certificate.bzl", "AndroidAppCertificateInfo")

ApexDepsInfo = provider(
    "",
    fields = {
        "transitive_deps": "Labels of targets that are depended on by this APEX.",
    },
)

ApexDepInfo = provider (
    "",
    fields = {
        "label": "Label of target",
        "is_external": "True if this target is an external dep to the APEX."
    },
)

_IGNORED_PACKAGES = [
    "build/bazel/platforms",
]
_IGNORED_REPOSITORIES = [
    "bazel_tools",
]
_IGNORED_RULE_KINDS = [
    "_license",
    "_license_kind",
]
_IGNORED_PROVIDERS = [
    AndroidAppCertificateInfo,
    ApexKeyInfo,
]

def _get_dep_targets(ctx, predicate):
    targets = []
    for a in dir(ctx.rule.attr):
        if a.startswith("_"):
            # Ignore private attributes
            continue
        value = getattr(ctx.rule.attr, a)
        vlist = value if type(value) == type([]) else [value]
        for item in vlist:
            if type(item) == "Target" and predicate(item):
                targets.append(item)
    return targets

def _should_skip_apex_dep(target, ctx):
    return (
        ctx.label.workspace_name in _IGNORED_REPOSITORIES or
        ctx.label.package in _IGNORED_PACKAGES or
        ctx.rule.kind in _IGNORED_RULE_KINDS or
        True in [p in target for p in _IGNORED_PROVIDERS]
    )

def _apex_dep_validation_aspect_impl(target, ctx):
    transitive_deps = []
    target_predicate = lambda target: ApexDepsInfo in target and not PrebuiltFileInfo in target
    for dep in _get_dep_targets(ctx, target_predicate):
        transitive_deps.append(dep[ApexDepsInfo].transitive_deps)

    if _should_skip_apex_dep(target, ctx):
        print("SKIP", ctx.label)
        return ApexDepsInfo(
            transitive_deps = depset(
                transitive = transitive_deps,
            ),
        )

    target_label = ctx.label
    is_external = False

    if "manual" in ctx.rule.attr.tags:
        target_label = None
        print("MANUAL", ctx.label, " ")
    else:
        apex_name = ctx.attr._apex_name[BuildSettingInfo].value
        base_apex_name = ctx.attr._base_apex_name[BuildSettingInfo].value
        apex_available_tags = [
            t.removeprefix("apex_available=")
            for t in ctx.rule.attr.tags
            if t.startswith("apex_available=")
        ]
        if "//apex_available:anyapex" in apex_available_tags or ApexInfo in target:
            pass
        elif base_apex_name not in apex_available_tags and apex_name not in apex_available_tags:
            # dependency is an "external" to APEX
            print("EXTERNAL DEP", ctx.label, [t for y in transitive_deps for t in y.to_list()])
            is_external = True
            transitive_deps = []

        if  "//apex_available:no_can_have_apex_variants" in apex_available_tags:
            target_label = None

        if ApexAvailableInfo in target:
            if not target[ApexAvailableInfo].platform_available:
                # these modules are built with updatability in mind
                print("NOT AVAILABLE FOR PLATFORM", ctx.label, " ")
                target_label = None

    if ApexInfo in target:
        target_label = None
        print("APEXINFO", ctx.label, " ")

    print("DIRECT DEPS", ctx.label, target_label, is_external, [t for y in transitive_deps for t in y.to_list()])

    direct_deps = [ApexDepInfo(
        label = target_label,
        is_external = is_external,
    )] if target_label else []

    return ApexDepsInfo(
        transitive_deps = depset(
            direct = direct_deps,
            transitive = transitive_deps,
        ),
    )

_BP2BUILD_LABEL_SUFFIXES = [
    # cc rules
    "_bp2build_cc_library_static",

    # protos
    "_cc_proto_lite",
    "_proto",
]

def _strip_bp2build_label_suffix(name):
    for suffix in sorted(_BP2BUILD_LABEL_SUFFIXES, reverse = True, key = len):
        if name.endswith(suffix):
            name = name[:len(name) - len(suffix)]
    return name


_apex_dep_validation_aspect = aspect(
    doc = "",
    implementation = _apex_dep_validation_aspect_impl,
    attr_aspects = ["*"],
    apply_to_generating_rules = True,
    attrs = {
        "_apex_name": attr.label(default = "//build/bazel/rules/apex:apex_name"),
        "_base_apex_name": attr.label(default = "//build/bazel/rules/apex:base_apex_name"),
    },
    required_aspect_providers = [ApexAvailableInfo],
)

def _apex_deps_validation_impl(ctx):
    transitive_deps = depset(
        transitive = [d[ApexDepsInfo].transitive_deps for d in ctx.attr.deps],
    )

    apex_deps_file = ctx.actions.declare_file(ctx.label.name + ".current_deps")
    dep_module_names = [
        _strip_bp2build_label_suffix(d.label.name)
        for d in transitive_deps.to_list()
        if not d.is_external
    ]
    ctx.actions.write(apex_deps_file, "\n".join(dep_module_names))

    validation_marker = ctx.actions.declare_file(ctx.label.name + ".allowed_deps")
    shell_command = """
        export module_diff=$(cat %s | awk -F "(" '{print $1}' | sed -e 's/^prebuilt_//g' | sort | comm -23 <(sort -u %s) -);
        export diff_size=$(echo "$module_diff" | wc -w);
        if [[ $diff_size -eq 0 ]]; then
            touch %s;
        else
            echo "There are $diff_size dependencies from an APEX to modules not in allowed_deps.txt:" $module_diff;
            exit 1;
        fi;
    """ % (ctx.file._allowed_deps_manifest.path, apex_deps_file.path, validation_marker.path)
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
        ),
    }
)
