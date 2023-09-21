# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

load("@bazel_skylib//lib:unittest.bzl", "analysistest")
load("//build/bazel/rules/sysprop:sysprop_library.bzl", "sysprop_library")
load(":java_sysprop_library.bzl", "java_sysprop_library")

def _gen_action_java_info(ctx):
    env = analysistest.begin(ctx)

    target_under_test = analysistest.target_under_test(env)
    target_javainfo = target_under_test[JavaInfo]
    print(str(target_javainfo))
    return analysistest.end(env)

java_info_test = analysistest.make(_gen_action_java_info)

def test_java_info():
    name = "java_info"
    sysprop_name = name + "_sysprop"
    sysprop_library(
        name = sysprop_name,
        srcs = [
            "foo.sysprop",
            "bar.sysprop",
        ],
    )
    java_sysprop_library(
        name = name,
        dep = sysprop_name,
    )

    test_name = name + "_test"
    java_info_test(
        name = test_name,
        target_under_test = name,
    )

    return test_name

def java_sysprop_library_test_suite(name):
    native.test_suite(
        name = name,
        tests = [test_java_info()],
    )
