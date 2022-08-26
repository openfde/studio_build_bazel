"""
Copyright (C) 2022 The Android Open Source Project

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

load(":cc_binary.bzl", "cc_binary")

gtest_copts = [
    "-DGTEST_OS_LINUX",  # TODO: fix this
    "-O0",
    "-g",
    "-DGTEST_HAS_STD_STRING",
]

# Set of tests known to pass with Bazel on deviceless (host) config
_deviceless_allowlist = [
    "//external/fmtlib:fmtlib_ostream_test",
    "//external/jemalloc_new:jemalloc5_stresstests",
    "//external/minijail:config_parser_unittest_gtest",
    "//external/minijail:mj_system_unittest_gtest",
    "//external/minijail:mj_util_unittest_gtest",
    "//external/zlib:zlib_tests",
    "//libnativehelper/tests:libnativehelper_internal_tests",
    "//libnativehelper/tests:libnativehelper_lazy_tests",
    "//libnativehelper/tests:libnativehelper_tests",
    "//system/core/libcrypto_utils/tests:libcrypto_utils_test",
    "//system/core/libcutils:libcutils_test",
    "//system/core/libutils:libutils_test",
    "//system/core/property_service/libpropertyinfoserializer:propertyinfoserializer_tests",
    "//system/libbase:libbase_result_constraint_test",
    "//system/libbase:libbase_test",
    "//system/libbase:libbase_tidy_test",
    "//system/memory/libmemunreachable:memunreachable_unit_test",
]

def _in_deviceless_allowlist(name):
    label = "//" + native.package_name() + ":" + name
    return label in _deviceless_allowlist

def cc_test(name, copts = [], **kwargs):
    if not _in_deviceless_allowlist(name):
        return

    # TODO(b/): support cc_test for device
    # Force deviceless host test for now.
    if kwargs.get("target_compatible_with") != None:
        kwargs.pop("target_compatible_with")

    cc_binary(
        name = name,
        copts = copts + gtest_copts,
        generate_cc_test = True,
        # TODO(b/): support cc_test for device
        target_compatible_with = [
            "//build/bazel/platforms/os:linux",
            "//build/bazel/platforms/arch:x86_64",
        ],
        **kwargs
    )
