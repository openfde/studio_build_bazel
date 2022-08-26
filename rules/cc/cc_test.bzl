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

"""cc_test macro for building native tests with Bazel."""

load(":cc_binary.bzl", "cc_binary")

# NOTE: Keep this in sync with cc/test.go#linkerFlags
_gtest_copts = select({
    "//build/bazel/platforms/os:linux_glibc": ["-DGTEST_OS_LINUX"],
    "//build/bazel/platforms/os:darwin": ["-DGTEST_OS_MAC"],
    "//build/bazel/platforms/os:windows": ["-DGTEST_OS_WINDOWS"],
    "//conditions:default": ["-DGTEST_OS_LINUX_ANDROID"],
}) + select({
    "//build/bazel/platforms/os:android": ["-O0", "-g"],
    "//conditions:default": [],
}) + ["-DGTEST_HAS_STD_STRING"]

_gtest_deps = [
    "//external/googletest/googletest:libgtest_main",
    "//external/googletest/googletest:libgtest",
]

_isolated_gtest_deps = [
    "//system/testing/gtest_extras:libgtest_isolated_main",
]

_isolated_gtest_dynamic_deps = [
    "//system/logging/liblog:liblog",
]

# Temporary allowlist to restrict the set of cc_tests that can be built by
# Bazel.
_deviceless_allowlist = [
    "//system/core/libutils:libutils_test",
    # TODO(b/): enable these.
    # "//external/fmtlib:fmtlib_ostream_test",
    # "//external/jemalloc_new:jemalloc5_stresstests",
    # "//external/minijail:config_parser_unittest_gtest",
    # "//external/minijail:mj_system_unittest_gtest",
    # "//external/minijail:mj_util_unittest_gtest",
    # "//external/zlib:zlib_tests",
    # "//libnativehelper/tests:libnativehelper_internal_tests",
    # "//libnativehelper/tests:libnativehelper_lazy_tests",
    # "//libnativehelper/tests:libnativehelper_tests",
    # "//system/core/libcrypto_utils/tests:libcrypto_utils_test",
    # "//system/core/libcutils:libcutils_test",
    # "//system/core/property_service/libpropertyinfoserializer:propertyinfoserializer_tests",
    # "//system/libbase:libbase_result_constraint_test",
    # "//system/libbase:libbase_test",
    # "//system/libbase:libbase_tidy_test",
    # "//system/memory/libmemunreachable:memunreachable_unit_test",
]

def _in_deviceless_allowlist(name):
    label = "//" + native.package_name() + ":" + name
    return label in _deviceless_allowlist

def cc_test(
        name,
        copts = [],
        deps = [],
        dynamic_deps = [],
        gtest = True,
        isolated = True,
        **kwargs):
    if not _in_deviceless_allowlist(name):
        return

    # NOTE: Keep this in sync with cc/test.go#linkerDeps
    if gtest:
        # TODO: handle ctx.useSdk() && ctx.Device() case to link against
        # the ndk variants of the gtest libs.
        if isolated:
            deps = deps + _isolated_gtest_deps
            dynamic_deps = dynamic_deps + _isolated_gtest_deps
        else:
            deps = deps + _gtest_deps
            copts = copts + _gtest_copts

    # A cc_test is essentially the same as a cc_binary. Let's reuse the
    # implementation for now and factor the common bits out as necessary.
    cc_binary(
        name = name,
        copts = copts,
        deps = deps,
        dynamic_deps = dynamic_deps,
        generate_cc_test = True,
        **kwargs
    )
