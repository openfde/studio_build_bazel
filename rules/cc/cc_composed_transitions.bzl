"""
Copyright (C) 2023 The Android Open Source Project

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

load(":fdo_profile_transitions.bzl", "fdo_profile_transition_impl")
load(
    ":cc_lto_transitions.bzl",
    "drop_lto_transition_impl",
    "lto_deps_transition_impl",
)

def _cc_lto_and_fdo_profile_outgoing_transition_impl(settings, attr):
    new_fdo_settings = fdo_profile_transition_impl(settings, attr)

    settings_without_codecov = dict(settings)
    settings_without_codecov.pop(
        "//command_line_option:collect_code_coverage",
    )
    new_lto_settings = lto_deps_transition_impl(
        settings_without_codecov,
        attr,
    )

    if new_fdo_settings == None:
        new_fdo_settings = {}
    if new_lto_settings == None:
        new_lto_settings = {}
    return new_fdo_settings | new_lto_settings

# This transition composes the LTO and FDO profile transitions for use on
# cc_shared_library
cc_lto_and_fdo_profile_outgoing_transition = transition(
    implementation = _cc_lto_and_fdo_profile_outgoing_transition_impl,
    inputs = [
        "//command_line_option:collect_code_coverage",
        "//command_line_option:features",
    ],
    outputs = [
        "//command_line_option:fdo_profile",
        "//command_line_option:features",
    ],
)

def _cc_lto_and_fdo_profile_incoming_transition_impl(settings, attr):
    new_fdo_settings = fdo_profile_transition_impl(settings, attr)

    settings_without_codecov = dict(settings)
    settings_without_codecov.pop(
        "//command_line_option:collect_code_coverage",
    )
    new_lto_settings = drop_lto_transition_impl(
        settings_without_codecov,
        attr,
    )

    if new_fdo_settings == None:
        new_fdo_settings = {}
    if new_lto_settings == None:
        new_lto_settings = {}
    return new_fdo_settings | new_lto_settings

cc_lto_and_fdo_profile_incoming_transition = transition(
    implementation = _cc_lto_and_fdo_profile_incoming_transition_impl,
    inputs = [
        "//command_line_option:collect_code_coverage",
        "//command_line_option:features",
    ],
    outputs = [
        "//command_line_option:fdo_profile",
        "//command_line_option:features",
    ],
)
