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

load(
    ":tradefed_test_config.bzl",
    "TRADEFED_TEST_CONFIG_ATTRIBUTES",
    "tradefed_test_config_impl",
)

TRADEFED_TEST_ATTRIBUTES = {
    "module_name": attr.string(),
    "type": attr.string(),
    "test": attr.label(),
    "_tradefed_test_template": attr.label(
        default = ":tradefed_test.sh.tpl",
        allow_single_file = True,
    ),
}

# Utilities
def _add_dicts(*dictionaries):
    """Creates a new `dict` that has all the entries of the given dictionaries.

    Args:
        *dictionaries: Dictionaries to be added.
    Returns:
        A new `dict` that has all the entries of the given dictionaries.
    """
    result = {}
    for d in dictionaries:
        result.update(d)
    return result

# Tests
def _tradefed_deviceless_test_impl(ctx):
    # generate script to run tradefed
    script = ctx.actions.declare_file("tradefed_test_%s.sh" % ctx.label.name)
    ctx.actions.expand_template(
        template = ctx.file._tradefed_test_template,
        output = script,
        is_executable = True,
        substitutions = {},
    )

    # gather run files
    runfiles = ctx.runfiles()
    tradefed_config = tradefed_test_config_impl(ctx)
    for dep in tradefed_config:
        runfiles = runfiles.merge(dep.default_runfiles)

    return [DefaultInfo(
        executable = script,
        runfiles = runfiles,
    )]

tradefed_deviceless_test = rule(
    doc = "A rule used to run host-side deviceless tests using Tradefed",
    attrs = _add_dicts(
        TRADEFED_TEST_ATTRIBUTES,
        TRADEFED_TEST_CONFIG_ATTRIBUTES,
    ),
    test = True,
    implementation = _tradefed_deviceless_test_impl,
)
