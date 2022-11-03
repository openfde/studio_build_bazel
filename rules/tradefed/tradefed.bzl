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
_config_templates = {
    "CCInfo": "//build/make/core:native_test_config_template.xml",
}

TRADEFED_TEST_ATTRIBUTES = {
    "test": attr.label(
        providers = [CcInfo],
        doc = "Test target to run in tradefed.",
    ),
    "_tradefed_test_sh_template": attr.label(
        default = ":tradefed.sh.tpl",
        allow_single_file = True,
        doc = "Template script to launch tradefed.",
    ),

    # Tradefed config specific attributes.
    "extra_configs": attr.string(
        doc = "Extra configs to extend into tradefed config file.",
    ),
    "test_install_base": attr.string(
        default = "/data/local/tmp",
        doc = "Directory to install the tests onto the device",
    ),
    "_config_templates": attr.label_list(
        default = _config_templates.values(),
        allow_files = True,
        doc = "List of templates to generate a tradefed config based on a provider type.",
    ),
}

# Generate tradefed config from template.
def _create_tradefed_test_config(ctx):
    out = ctx.actions.declare_file(ctx.attr.name + ".tradefed.config")

    module_name = ctx.attr.test.label.name

    # Choose template file based on test target provider.
    template_file = None
    key = ""
    if CcInfo in ctx.attr.test:
        key = "CCInfo"

    # TODO fill out more providers
    for t in ctx.attr._config_templates:
        t_name = "//" + t.label.package + ":" + t.label.name
        if t_name == _config_templates[key]:
            template_file = t.files.to_list()[0]
            break
    if not template_file:
        fail(
            "Unsupported provider for tradefed config generation -" +
            str(ctx.attr.test),
        )

    ctx.actions.expand_template(
        template = template_file,
        output = out,
        substitutions = {
            "{MODULE}": module_name,
            "{EXTRA_CONFIGS}": ctx.attr.extra_configs,
            "{TEST_INSTALL_BASE}": ctx.attr.test_install_base,
        },
    )
    return out

# Generate and run tradefed bash script.
def _tradefed_device_impl(ctx):
    # Generate tradefed config.
    config = _create_tradefed_test_config(ctx)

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
    runfiles = runfiles.merge(ctx.runfiles(files = [config]))

    return [DefaultInfo(
        executable = script,
        runfiles = runfiles,
    )]

tradefed_device_test = rule(
    doc = "A rule used to run device tests using Tradefed",
    attrs = TRADEFED_TEST_ATTRIBUTES,
    test = True,
    implementation = _tradefed_device_impl,
)
