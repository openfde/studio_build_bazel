# Copyright (C) 2023 The Android Open Source Project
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

load("@bazel_skylib//lib:selects.bzl", "selects")
load("@bazel_skylib//rules:common_settings.bzl", "BuildSettingInfo")
load("//build/bazel/product_config:product_variables_providing_rule.bzl", "ProductVariablesInfo")
load("//build/bazel/rules/common:api.bzl", "api")

def maybe_override_apex_min_sdk_version(ctx, min_sdk_version):
    """
    Override a min_sdk_version with product config's ApexGlobalMinSdkVersionOverride if higher.

    Normalizes string codenames to API ints for direct comparisons.

    Args:
      ctx: The rule ctx. The rule must have a _product_variables attribute.
      min_sdk_version: The min_sdk_version to potentially be overridden, as a string.
        Can be "current", or a number.
    Returns:
      Either min_sdk_version or override_min_sdk_version, converted to a string representation of a number.
    """
    override_min_sdk_version = ctx.attr._product_variables[ProductVariablesInfo].ApexGlobalMinSdkVersionOverride
    if not min_sdk_version:
        return ""
    if min_sdk_version == "current":
        min_sdk_version = "10000"
    if not str(min_sdk_version).isdigit():
        fail("%s must only contain digits." % min_sdk_version)

    min_api_level = int(min_sdk_version)

    if str(override_min_sdk_version).isdigit():
        override_api_level = int(override_min_sdk_version)
    else:
        override_api_level = api.api_levels.get(override_min_sdk_version, -1)

    # Only override version numbers upwards.
    if override_api_level > min_api_level:
        min_api_level = override_api_level

    return str(min_api_level)

ApexMinSdkVersionProvider = provider(
    fields = {
        "value": "The min_sdk_version of the apex this module is being compiled for. Takes into account the ApexGlobalMinSdkVersionOverride product config variable, and also the mixed-build specific override.",
    },
)

def _apex_min_sdk_version_helper_impl(ctx):
    mixed_builds = ctx.attr._mixed_builds_min_sdk_version[BuildSettingInfo].value
    if mixed_builds:
        result = mixed_builds
    else:
        result = maybe_override_apex_min_sdk_version(ctx, ctx.attr._raw_min_sdk_version[BuildSettingInfo].value)

    return [
        ApexMinSdkVersionProvider(value = result),
    ]

apex_min_sdk_version_helper = rule(
    implementation = _apex_min_sdk_version_helper_impl,
    attrs = {
        "_product_variables": attr.label(default = "//build/bazel/product_config:product_vars"),
        "_raw_min_sdk_version": attr.label(default = "//build/bazel/rules/apex:raw_min_sdk_version"),
        "_mixed_builds_min_sdk_version": attr.label(default = "//build/bazel/rules/apex:mixed_builds_min_sdk_version"),
    },
)

def _not_config_setting(name, config_setting):
    native.alias(
        name = name,
        actual = select({
            config_setting: "//build/bazel/rules:always_off_config_setting",
            "//conditions:default": "//build/bazel/rules:always_on_config_setting",
        }),
    )

def _match_any_or_false(name, match_any):
    if not match_any:
        native.alias(
            name = name,
            actual = "//build/bazel/rules:always_off_config_setting",
        )
    else:
        selects.config_setting_group(
            name = name,
            match_any = match_any,
        )

def _min_sdk_version_with_override_config_setting(*, name, min_sdk_version):
    """
    This macro creates a config_setting that takes the maximum value of
    //build/bazel/rules/apex:raw_min_sdk_version and
    //build/bazel/rules/apex:apex_global_min_sdk_version_override and matches only if their
    maximum produces the provided min_sdk_version.

    It's a pain to express this logic in build settings, but the basic idea is to that either
    raw_min_sdk_version or apex_global_min_sdk_version_override must be equal to min_sdk_version,
    and the other must not be greater than min_sdk_version. So first we make build settings
    that are all the values of each variable greater tha min_sdk_version, invert them, and then
    AND that with the exact desired value of the other variable. Then we OR the two variable's
    exact matches together.
    """
    _match_any_or_false(
        name = name + "_override_is_higher",
        match_any = ["//build/bazel/rules/apex:apex_global_min_sdk_version_override_" + str(level) for level in api.api_levels.values() if level > min_sdk_version],
    )

    _not_config_setting(
        name = name + "_override_is_less_than_or_equal",
        config_setting = ":" + name + "_override_is_higher",
    )

    _match_any_or_false(
        name = name + "_raw_is_higher",
        match_any = ["//build/bazel/rules/apex:raw_min_sdk_version_" + str(level) for level in api.api_levels.values() if level > min_sdk_version],
    )

    _not_config_setting(
        name = name + "_raw_is_less_than_or_equal",
        config_setting = ":" + name + "_raw_is_higher",
    )

    selects.config_setting_group(
        name = name + "_method_1",
        match_all = [
            "//build/bazel/rules/apex:raw_min_sdk_version_" + str(min_sdk_version),
            ":" + name + "_override_is_less_than_or_equal",
        ],
    )

    selects.config_setting_group(
        name = name + "_method_2",
        match_all = [
            "//build/bazel/rules/apex:apex_global_min_sdk_version_override_" + str(min_sdk_version),
            ":" + name + "_raw_is_less_than_or_equal",
        ],
    )

    selects.config_setting_group(
        name = name,
        match_any = [
            ":" + name + "_method_1",
            ":" + name + "_method_2",
        ],
    )

def min_sdk_version_with_override_and_mixed_builds_config_setting(*, name, min_sdk_version):
    """
    This macro takes a config setting of the mixed_builds config setting for the given sdk version,
    or the _min_sdk_version_with_override_config_setting if the mixed_builds config setting isn't
    set. It is the build setting equivalent of apex_min_sdk_version_helper.
    """
    _min_sdk_version_with_override_config_setting(
        name = name + "_without_mixed_builds",
        min_sdk_version = min_sdk_version,
    )

    selects.config_setting_group(
        name = name + "_any_other_mixed_build_version",
        match_any = [
            ":mixed_builds_min_sdk_version_" + str(level)
            for level in api.api_levels.values()
            if level != str(min_sdk_version)
        ],
    )

    _not_config_setting(
        name = name + "_not_any_other_mixed_build_version",
        config_setting = ":" + name + "_any_other_mixed_build_version",
    )

    selects.config_setting_group(
        name = name + "_without_mixed_builds_and_not_any_other_mixed_builds_version",
        match_all = [
            ":" + name + "_without_mixed_builds",
            ":" + name + "_not_any_other_mixed_build_version",
        ],
    )

    selects.config_setting_group(
        name = name,
        match_any = [
            ":" + name + "_without_mixed_builds_and_not_any_other_mixed_builds_version",
            ":mixed_builds_min_sdk_version_" + str(min_sdk_version),
        ],
    )
