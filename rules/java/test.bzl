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
load("//build/bazel/rules/java:library.bzl", "java_library")
load("//build/bazel/rules:filegroup.bzl", "filegroup")
load("//build/bazel/rules/tradefed:tradefed.bzl", "tradefed_test_suite")

def java_test(
        name = "",
        deps = [],
        srcs = [],
        runtime_deps = [],
        target_compatible_with = [],
        **kwargs):
    # forward arguments to _java_test because we'll need to hook into tradefed.

    #    java_library(
    #        name = name,
    #        deps = deps,
    #        srcs = srcs,
    #        target_compatible_with = target_compatible_with,
    #        **kwargs
    #    )
    # print(test_config)

    #    #    filegroup(
    #    #        name = "aaaaa",
    #    #        srcs = ["HelloWorldHostTest.jar"],
    #    #    )
    #    native.genrule(
    #        name = "HelloWorldHostTest111.jar",
    #        srcs = ["HelloWorldHostTest.jar"],
    #        outs = ["HelloWorldHostTest111.jar"],
    #        cmd = "cp $(SRCS) $(OUTS)",
    #    )
    _java_library(
        name = name,
        srcs = srcs,
        deps = deps,
        target_compatible_with = target_compatible_with,
        visibility = ["//visibility:private"],
        **kwargs
    )
    tradefed_test_suite(
        name = name + "_suite",
        test_dep = name,
        test_config = None,
        template_configs = None,
        template_install_base = None,
        tags = ["manual"],
        deviceless_test_config = "//build/make/core:java_host_unit_test_config_template.xml",
        visibility = ["//visibility:public"],
    )
