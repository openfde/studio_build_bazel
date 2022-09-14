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

def tradefed_test_config(**kwargs):
    _tradefed_test_config(
        **kwargs
    )

def _tradefed_test_config_impl(ctx):
    out = ctx.actions.declare_file(ctx.attr.name + ".xml")
    ctx.actions.expand_template(
        template = ctx.file.template,
        output = out,
        substitutions = {
            "{MODULE}": ctx.attr.module,
            "{EXTRA_CONFIGS}": ctx.attr.extra_configs,
            "{TEST_INSTALL_BASE}": ctx.attr.test_install_base,
        },
    )
    return [DefaultInfo(files = depset([out]))]

_tradefed_test_config = rule(
    implementation = _tradefed_test_config_impl,
    attrs = {
        "module": attr.string(default = ""),
        "extra_configs": attr.string(default = ""),
        "test_install_base": attr.string(default = "/data/local/tmp"),
        "template": attr.label(
            default = "//build/bazel/rules/tradefed:config_cc.tpl",
            allow_single_file = True,
        ),
    },
)
