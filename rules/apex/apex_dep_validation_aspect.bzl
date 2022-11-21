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
    return ApexDepsInfo(
        transitive_deps = depset(
            direct = [target.label],
            transitive = transitive_deps,
        ),
    )

apex_dep_validation_aspect = aspect(
    doc = "",
    implementation = _apex_dep_validation_aspect_impl,
    attr_aspects = ["*"],
    apply_to_generating_rules = True,
    provides = [ApexDepsInfo],
)
