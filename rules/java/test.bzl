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

load("@rules_java//java:defs.bzl", _java_library = "java_library")
load("//build/bazel/rules/tradefed:tradefed.bzl", "tradefed_test_suite")

HOST_TEST_TEMPLATE = "//build/make/core:java_host_unit_test_config_template.xml"

def java_test(
        name = "",
        srcs = [],
        deps = [],
        tags = [],
        visibility = None,
        target_compatible_with = [],
        **kwargs):
    # tradefed_test_suite uses the .jar from this _java_library to execute tests.
    _java_library(
        name = name,
        srcs = srcs,
        deps = deps,
        tags = tags + ["manual"],
        visibility = visibility,
        target_compatible_with = target_compatible_with,
        **kwargs
    )
    tradefed_test_suite(
        name = name + "_suite",
        test_dep = name,
        test_config = None,
        template_configs = None,
        template_install_base = None,
        tags = tags,
        visibility = visibility,
        deviceless_test_config = HOST_TEST_TEMPLATE,
    )
