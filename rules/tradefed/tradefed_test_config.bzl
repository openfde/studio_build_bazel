"""
Copyright (C) 2022 The Android Open Source Project

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under thes License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
"""

_allowed_types = [
    "cc_host",
    "cc",
]
_templates = [
    ":config_cc_host.tpl",
    ":config_cc.tpl",
]

TRADEFED_TEST_CONFIG_ATTRIBUTES = {
    "type": attr.string(),
    "module_name": attr.string(),
    "extra_configs": attr.string(),
    "test_install_base": attr.string(default = "/data/local/tmp"),
    "_templates": attr.label_list(
        default = _templates,
        allow_files = True,
    ),
}

def tradefed_test_config_impl(ctx):
    """Create test configs from templates for tradfed

    Args:
      ctx: context, used for declaring actions and new files and providing _aidl_tool
    Returns:
      list of DefaultInfo
    """
    out = ctx.actions.declare_file(ctx.attr.name + ".xml")

    if ctx.attr.type not in _allowed_types:
        fail("unknown type:", ctx.attr.type, "valid types:", _allowed_types)
    index = _allowed_types.index(ctx.attr.type)
    template = ctx.files._templates[index]

    ctx.actions.expand_template(
        template = template,
        output = out,
        substitutions = {
            "{MODULE}": ctx.attr.module_name,
            "{EXTRA_CONFIGS}": ctx.attr.extra_configs,
            "{TEST_INSTALL_BASE}": ctx.attr.test_install_base,
        },
    )
    runfiles = ctx.runfiles(files = [out])
    return [DefaultInfo(runfiles = runfiles)]

tradefed_test_config = rule(
    implementation = tradefed_test_config_impl,
    attrs = TRADEFED_TEST_CONFIG_ATTRIBUTES,
)
