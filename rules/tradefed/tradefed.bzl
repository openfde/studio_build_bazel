# Copyright (C) 2022 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

load("@bazel_skylib//lib:dicts.bzl", "dicts")

def _tradefed_always_host_transition_impl(settings, attr):
    old_platform = str(settings["//command_line_option:platforms"][0])
    if old_platform.endswith("_linux_x86_64"):
        new_platform = old_platform
    else:
        new_platform = old_platform + "_linux_x86_64"
    return {
        "//command_line_option:platforms": new_platform,
    }

_tradefed_always_host_transition = transition(
    implementation = _tradefed_always_host_transition_impl,
    inputs = ["//command_line_option:platforms"],
    outputs = ["//command_line_option:platforms"],
)

def _tradefed_always_device_transition_impl(settings, attr):
    old_platform = str(settings["//command_line_option:platforms"][0])
    if old_platform.endswith("_linux_x86_64"):
        new_platform = old_platform.removesuffix("_linux_x86_64")
    else:
        new_platform = old_platform
    return {
        "//command_line_option:platforms": new_platform,
    }

_tradefed_always_device_transition = transition(
    implementation = _tradefed_always_device_transition_impl,
    inputs = ["//command_line_option:platforms"],
    outputs = ["//command_line_option:platforms"],
)

_TRADEFED_TEST_ATTRIBUTES = {
    "test_identifier": attr.string(),
    "_tradefed_test_sh_template": attr.label(
        default = ":tradefed.sh.tpl",
        allow_single_file = True,
        doc = "Template script to launch tradefed.",
    ),
    "_tradefed_dependencies": attr.label_list(
        default = [
            "//prebuilts/runtime:prebuilt-runtime-adb",
            "//tools/tradefederation/prebuilts/filegroups/tradefed:bp2build_all_srcs",
            "//tools/tradefederation/prebuilts/filegroups/suite:compatibility-host-util-prebuilt",
            "//tools/tradefederation/prebuilts/filegroups/suite:compatibility-tradefed-prebuilt",
            "//tools/asuite/atest:atest-tradefed",
            "//tools/asuite/atest/bazel/reporter:bazel-result-reporter",
        ],
        doc = "Files needed on the PATH to run tradefed",
        cfg = "exec",
    ),
    "test_config": attr.label(
        allow_single_file = True,
        doc = "Test/Tradefed config.",
    ),
    "template_test_config": attr.label(
        allow_single_file = True,
        doc = "Template to generate test config.",
    ),
    "template_configs": attr.string_list(
        doc = "Extra tradefed config options to extend into generated test config.",
    ),
    "template_install_base": attr.string(
        default = "/data/local/tmp",
        doc = "Directory to install tests onto the device for generated config",
    ),
    "_allowlist_function_transition": attr.label(
        default = "@bazel_tools//tools/allowlists/function_transition_allowlist",
    ),
}

def _tradefed_deviceless_test_impl(ctx):
    return _tradefed_test_impl(
        ctx,
        is_host_driven = True,
        needs_connected_device = False,
        tradefed_options = [
            "--null-device",  # don't allocate a device
            "--prioritize-host-config",
            "--skip-host-arch-check",
        ],
    )

tradefed_deviceless_test = rule(
    cfg = _tradefed_always_host_transition,
    attrs = dicts.add(_TRADEFED_TEST_ATTRIBUTES, {
        "test": attr.label(
            cfg = _tradefed_always_host_transition,
            providers = [[CcInfo]],
            doc = "Test target to run in tradefed.",
        ),
    }),
    test = True,
    implementation = _tradefed_deviceless_test_impl,
    doc = """A rule used to run host deviceless tests using Tradefed.

Generally tests that use one of the following runners (not exhaustive):

- com.android.compatibility.common.tradefed.testtype.JarHostTest (java_test_host).
- com.android.tradefed.testtype.HostTest
- com.android.tradefed.testtype.HostGTest (cc_test_host)
- com.android.tradefed.testtype.python.PythonBinaryHostTest

These are tests built and executed on the host, and do NOT need a
connected device to run.
""",
)

def _tradefed_device_driven_test_impl(ctx):
    return _tradefed_test_impl(
        ctx,
        is_host_driven = False,
        needs_connected_device = True,
    )

tradefed_device_driven_test = rule(
    cfg = _tradefed_always_host_transition,
    attrs = dicts.add(_TRADEFED_TEST_ATTRIBUTES, {
        "test": attr.label(
            cfg = _tradefed_always_device_transition,
            providers = [[CcInfo]],
            doc = "Test target to run in tradefed.",
        ),
    }),
    test = True,
    implementation = _tradefed_device_driven_test_impl,
    doc = """A rule used to run device-driven tests using Tradefed

Generally tests that use one of the following runners (not exhaustive):

- com.android.tradefed.testtype.AndroidJUnitTest (android instrumentation test).
- com.android.tradefed.testtype.GTest (native device tests)
- com.android.compatibility.testtype.LibcoreTest
- com.android.compatibility.testtype.DalvikTest
- com.android.compatibility.tradefed.CtsRootTradefedTest

This results in a single tradefed invocation for a device driven test that uses
plugins like SuiteApkInstaller. Tradefed is still executed on the host,
but the test is driven entirely on the device.""",
)

def _tradefed_host_driven_device_test_impl(ctx):
    return _tradefed_test_impl(
        ctx,
        is_host_driven = True,
        needs_connected_device = True,
    )

tradefed_host_driven_device_test = rule(
    cfg = _tradefed_always_host_transition,
    attrs = dicts.add(_TRADEFED_TEST_ATTRIBUTES, {
        "test": attr.label(
            cfg = _tradefed_always_host_transition,
            providers = [[CcInfo]],
            doc = "Test target to run in tradefed.",
        ),
    }),
    test = True,
    implementation = _tradefed_host_driven_device_test_impl,
    doc = """A rule used to run host-driven device tests using Tradefed

Generally tests that use one of the following runners (not exhaustive):

- com.android.compatibility.common.tradefed.testtype.JarHostTest (java_test_host).
- com.android.tradefed.testtype.HostTest
- com.android.tradefed.testtype.HostGTest (cc_test_host)
- com.android.tradefed.testtype.mobly.MoblyBinaryHostTest
- com.android.tradefed.testtype.python.PythonBinaryHostTest

These are tests built and executed on the host, but may rely on Tradefed
plugins to install data onto the device during the test, like
PushFilePreparer or SuiteApkInstaller.
""",
)

# Get test config if specified or generate test config from template.
def _get_or_generate_test_config(ctx):
    # Validate input
    total = 0
    if ctx.file.test_config:
        total += 1
    if ctx.file.template_test_config:
        total += 1
    if total != 1:
        fail("Exactly one of test_config or test_config_template should be provided, but got: " +
             "%s %s" % (ctx.file.test_config, ctx.file.template_test_config))

    # If existing tradefed config is specified, symlink to it and return early.
    out = ctx.actions.declare_file(ctx.attr.name + ".config")
    if ctx.file.test_config:
        ctx.actions.symlink(
            output = out,
            target_file = ctx.file.test_config,
        )
        return out

    # No test config specified, generate config from template. Join extra
    # configs together and add xml spacing indent.
    ctx.actions.expand_template(
        template = ctx.file.template_test_config,
        output = out,
        substitutions = {
            "{MODULE}": ctx.attr.test_identifier,
            "{EXTRA_CONFIGS}": "\n    ".join(ctx.attr.template_configs),
            "{TEST_INSTALL_BASE}": ctx.attr.template_install_base,
        },
    )
    return out

# Generate tradefed result reporter config.
def _create_result_reporter_config(ctx):
    result_reporters_config_file = ctx.actions.declare_file("result-reporters.xml")
    config_lines = [
        "<?xml version=\"1.0\" encoding=\"utf-8\"?>",
        "<configuration>",
    ]

    result_reporters = [
        "com.android.tradefed.result.BazelExitCodeResultReporter",
        "com.android.tradefed.result.BazelXmlResultReporter",
    ]
    for result_reporter in result_reporters:
        config_lines.append("    <result_reporter class=\"%s\" />" % result_reporter)
    config_lines.append("</configuration>")

    ctx.actions.write(result_reporters_config_file, "\n".join(config_lines))
    return result_reporters_config_file

# Generate and run tradefed bash script entry point and associated runfiles.
def _tradefed_test_impl(
        ctx,
        needs_connected_device = False,
        is_host_driven = True,
        tradefed_options = []):
    # Get or generate test config.
    test_config = _get_or_generate_test_config(ctx)

    # Generate result reporter config file.
    report_config = _create_result_reporter_config(ctx)

    # TODO(jingwen): fix this fragile code.
    # Symlink file names if `__internal_binary` was appended in a previous rule.
    targets = []
    test_target = ctx.attr.test[0]
    for f in test_target.files.to_list():
        if "__internal_binary" in f.basename:
            file_name = f.basename.replace("__internal_binary", "")
            out = ctx.actions.declare_file(file_name)
            ctx.actions.symlink(
                output = out,
                target_file = f,
            )
            targets.append(out)
        else:
            targets.append(f)

    # Symlink tradefed dependencies.
    for f in ctx.files._tradefed_dependencies:
        out = ctx.actions.declare_file(f.basename)
        ctx.actions.symlink(
            output = out,
            target_file = f,
        )
        targets.append(out)

    # Gather runfiles.
    runfiles = ctx.runfiles()
    runfiles = runfiles.merge_all([
        test_target.default_runfiles,
        ctx.runfiles(files = targets + [test_config, report_config]),
    ])

    # Generate script to run tradefed.
    script = ctx.actions.declare_file("%s.sh" % ctx.label.name)
    ctx.actions.expand_template(
        template = ctx.file._tradefed_test_sh_template,
        output = script,
        is_executable = True,
        substitutions = {
            "{MODULE}": ctx.attr.test_identifier,
            "{additional_tradefed_options}": " ".join(tradefed_options),
        },
    )

    return [DefaultInfo(
        executable = script,
        runfiles = runfiles,
    )]
