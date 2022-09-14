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

# Types where generating a tradefed config is supported.
# These map to the template specified in _config_templates
_allowed_types = [
    "cc_host",
    "cc",
]

_config_templates = [
    "//build/make/core:native_host_test_config_template.xml",
    "//build/make/core:native_test_config_template.xml",
]

TRADEFED_TEST_ATTRIBUTES = {
    "module_name": attr.string(),
    "test": attr.label(
        providers = [CcInfo],
        allow_single_file = True,
    ),
    "_tradefed_test_sh_template": attr.label(
        default = ":tradefed.sh.tpl",
        allow_single_file = True,
    ),

    # config attributes
    "type": attr.string(values = _allowed_types),
    "extra_configs": attr.string(),
    "test_install_base": attr.string(default = "/data/local/tmp"),
    "_config_templates": attr.label_list(
        default = _config_templates,
        allow_files = True,
    ),
}

# Generate tradefed config from template.
def _tradefed_test_config_impl(ctx):
    out = ctx.actions.declare_file(ctx.attr.name + ".xml")

    index = _allowed_types.index(ctx.attr.type)
    template = ctx.files._config_templates[index]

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
    return DefaultInfo(runfiles = runfiles)

# Generate and run tradfed bash script.
def _tradefed_deviceless_impl(ctx):
    # Generate tradefed config.
    config = _tradefed_test_config_impl(ctx)

    # Generate script to run tradefed.
    script = ctx.actions.declare_file("tradefed_test_%s.sh" % ctx.label.name)
    ctx.actions.expand_template(
        template = ctx.file._tradefed_test_sh_template,
        output = script,
        is_executable = True,
        substitutions = {},
    )

    # Gather runfiles.
    runfiles = ctx.runfiles()
    runfiles = runfiles.merge(ctx.attr.test.default_runfiles)
    runfiles = runfiles.merge(config.default_runfiles)

    return [DefaultInfo(
        executable = script,
        runfiles = runfiles,
    )]

tradefed_deviceless_test = rule(
    doc = "A rule used to run host-side deviceless tests using Tradefed",
    attrs = TRADEFED_TEST_ATTRIBUTES,
    test = True,
    implementation = _tradefed_deviceless_impl,
)
