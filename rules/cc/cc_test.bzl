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

"""cc_test macro for building native tests with Bazel."""

load(
    "//build/bazel/rules/tradefed:tradefed.bzl",
    "FILTER_GENERATOR_SUFFIX",
    "LANGUAGE_CC",
    "TEST_DEP_SUFFIX",
    "cc_test_filter_generator",
    "tradefed_test_suite",
)
load(":cc_binary.bzl", "cc_binary")

# TODO(b/244559183): Keep this in sync with cc/test.go#linkerFlags
_gtest_copts = select({
    "//build/bazel_common_rules/platforms/os:linux_glibc": ["-DGTEST_OS_LINUX"],
    "//build/bazel_common_rules/platforms/os:darwin": ["-DGTEST_OS_MAC"],
    "//build/bazel_common_rules/platforms/os:windows": ["-DGTEST_OS_WINDOWS"],
    "//conditions:default": ["-DGTEST_OS_LINUX_ANDROID"],
}) + select({
    "//build/bazel_common_rules/platforms/os:android": [],
    "//conditions:default": [
        "-O0",
        "-g",
    ],  # here, default == host platform
}) + [
    "-DGTEST_HAS_STD_STRING",
    "-Wno-unused-result",  # TODO(b/244433518): Figure out why this is necessary in the bazel compile action.
]

def cc_test(
        name,
        srcs,
        copts = [],
        deps = [],
        dynamic_deps = [],
        gtest = True,
        tags = [],
        tidy = None,
        tidy_checks = None,
        tidy_checks_as_errors = None,
        tidy_flags = None,
        tidy_disabled_srcs = None,
        tidy_timeout_srcs = None,
        test_config = None,
        dynamic_config = None,
        template_test_config = None,
        template_configs = [],
        template_install_base = None,
        require_root = False,
        runs_on = [],
        suffix = "",
        visibility = None,
        target_compatible_with = None,
        **kwargs):
    """cc_test macro for building and running native device or deviceless tests with Bazel.

    Args:
      name: the name of this target.
      srcs: the list of source files that are processed to create the target.
      copts: copts
      deps: dependencies
      dynamic_deps: dynamic library dependencies
      gtest: whether this is a GTest test
      tags: Tags for the test binary target and test suite target.
      tidy: clang_tidy
      tidy_checks: clang_tidy checks
      tidy_checks_as_errors: clang_tidy checks as errors
      tidy_flags: clang_tidy flags
      tidy_disabled_srcs: clang_tidy excluded srcs
      tidy_timeout_srcs: clang_tidy timeout
      test_config: explicitly use this tradefed config xml (no templating will be done).
      dynamic_config: tradefed dynamic configuration file. deprecated, only available for old tests.
      template_test_config: explicitly use this tradefed config template xml instead of the rule's defaults.
      template_configs: extra lines to add to the tradefed config xml.
      template_install_base: sets where the test will be installed on device.
      require_root: sets RootTargetPreparer in the tradefed test config.
      runs_on: the execution mode of this test, whether it runs on the host, or if it requires a device.
      suffix: suffix to append to the test executable, e.g. "32" or "64"
      visibility: bazel visibility declarations for this target.
    """

    # NOTE: Keep this in sync with cc/test.go#linkerDeps
    if gtest:
        # TODO(b/244433197): handle ctx.useSdk() && ctx.Device() case to link against the ndk variants of the gtest libs.
        copts = copts + _gtest_copts

    test_filter_generator_name = name + FILTER_GENERATOR_SUFFIX
    cc_test_filter_generator(
        name = test_filter_generator_name,
        srcs = srcs,
        module_name = name,
        tags = ["manual"],
        visibility = ["//visibility:private"],
    )

    # A cc_test is essentially the same as a cc_binary. Let's reuse the
    # implementation for now and factor the common bits out as necessary.
    test_dep_name = name + TEST_DEP_SUFFIX
    cc_binary(
        name = test_dep_name,
        srcs = srcs,
        copts = copts,
        deps = deps,
        dynamic_deps = dynamic_deps,
        generate_cc_test = True,
        tidy = tidy,
        tidy_checks = tidy_checks,
        tidy_checks_as_errors = tidy_checks_as_errors,
        tidy_flags = tidy_flags,
        tidy_disabled_srcs = tidy_disabled_srcs,
        tidy_timeout_srcs = tidy_timeout_srcs,
        tags = tags + ["manual"],
        suffix = suffix,
        target_compatible_with = target_compatible_with,
        visibility = visibility,
        **kwargs
    )

    tradefed_test_suite(
        name = name,
        device_driven_test_config = "//build/make/core:native_test_config_template.xml",
        deviceless_test_config = "//build/make/core:native_host_test_config_template.xml",
        dynamic_config = dynamic_config,
        host_driven_device_test_config = "//build/make/core:native_host_test_config_template.xml",
        require_root = require_root,
        runs_on = runs_on,
        suffix = suffix,
        tags = tags,
        template_configs = template_configs,
        template_install_base = template_install_base,
        template_test_config = template_test_config,
        test_config = test_config,
        test_dep = test_dep_name,
        test_filter_generator = test_filter_generator_name,
        test_language = LANGUAGE_CC,
        visibility = visibility,
    )
