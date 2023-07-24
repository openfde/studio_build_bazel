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

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")
load("//build/bazel/rules/cc:cc_library_static.bzl", "cc_library_static")
load(":rule.bzl", "android_binary_aosp_internal")

def _android_binary_aosp_internal_providers_test_impl(ctx):
    """Basic analysis test that checks android_binary_aosp_internal returns AndroidBinaryNativeLibsInfo.

    Also checks that the provider contains a list of expected .so files.

    Args:
        ctx: The analysis test context

    Returns:
        The analysis test result
    """
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)

    asserts.true(
        env,
        AndroidBinaryNativeLibsInfo in target,
    )

    # dict that is populated from the expected_so_files attr, and checked for consistency
    # against AndroidBinaryNativeLibsInfo.native_libs
    found_file_info = dict()
    for expected_file in ctx.attr.expected_so_files:
        found_file_info[expected_file] = False

    for lib_depset in target[AndroidBinaryNativeLibsInfo].native_libs.values():
        for lib in lib_depset.to_list():
            basename = lib.basename

            # The file from the provider must exist in found_file_info
            asserts.true(
                env,
                basename in found_file_info,
            )

            # Mark the file as found in found_file_info
            found_file_info[basename] = True

    # Check that all files in found_file_info have been found in the returned provider.
    asserts.true(
        env,
        False not in found_file_info.values(),
    )

    return analysistest.end(env)

android_binary_aosp_internal_providers_test = analysistest.make(
    _android_binary_aosp_internal_providers_test_impl,
    attrs = dict(
        expected_so_files = attr.string_list(),
    ),
)

def _make_fake_file(name, extension = ".cc"):
    """Writes an empty file to the given filename.

    Args:
        name: The name of the label, and also the file
        extension: The extension with which to name the file.

    Returns:
        A struct containing label name and filename information.
    """
    fake_filename = name + extension
    native.genrule(
        name = name,
        srcs = [],
        outs = [fake_filename],
        cmd = "echo > $@",
    )

    return struct(
        name = name,
        filename = fake_filename,
    )

def _make_deps_for_test(name):
    """Generates a series of fake empty mock files for tests.

    Args:
        name: The name of the test label.

    Returns:
        A struct containing mock file information.
    """

    # Generate empty src files
    fake_cc_static_dep = _make_fake_file(name + "_fake_cc_dep_DO_NOT_USE", extension = ".cc")
    fake_cc_static_dep_hdr = _make_fake_file(name + "_fake_cc_dep_hdr_DO_NOT_USE", extension = ".h")
    fake_cc_src = _make_fake_file(name + "_fake_cc_src_DO_NOT_USE", extension = ".cc")
    fake_cc_src_stub = _make_fake_file(name + "_fake_cc_src_stub_DO_NOT_USE", extension = ".cc")
    fake_cc_src_depends_on_stub = _make_fake_file(name + "_fake_cc_src_depends_on_stub_DO_NOT_USE", extension = ".cc")
    fake_stubs_symbol_file = _make_fake_file(name + "_fake_stub_symbol_file_DO_NOT_USE", extension = ".txt")
    fake_java_src = _make_fake_file(name + "_fake_java_src_DO_NOT_USE", extension = ".java")
    fake_manifest = _make_fake_file(name + "_AndroidManifest", ".xml")

    # Labels for the mock libraries
    fake_cc_library_shared = name + "_fake_cc_library_shared"
    fake_cc_library_shared_stub = name + "_fake_cc_library_shared_stub"
    fake_cc_library_shared_depends_on_stub = name + "_fake_cc_library_shared_depends_on_stub"
    fake_cc_library_static = name + "_fake_cc_library_static"

    cc_library_static(
        name = fake_cc_library_static,
        srcs = [fake_cc_static_dep.filename],
        hdrs = [fake_cc_static_dep_hdr.filename],
        deps = ["//libnativehelper:jni_headers"],
    )
    cc_library_shared(
        name = fake_cc_library_shared,
        srcs = [fake_cc_src.filename],
        deps = [":" + fake_cc_library_static],
    )
    cc_library_shared(
        name = fake_cc_library_shared_stub,
        srcs = [fake_cc_src_stub.filename],
        deps = [":" + fake_cc_library_static],
        stubs_symbol_file = fake_stubs_symbol_file.filename,
    )
    cc_library_shared(
        name = fake_cc_library_shared_depends_on_stub,
        srcs = [fake_cc_src_depends_on_stub.filename],
        deps = [":" + fake_cc_library_shared_stub],
    )

    return struct(
        name = name,
        fake_cc_library_shared = fake_cc_library_shared,
        fake_cc_library_shared_depends_on_stub = fake_cc_library_shared_depends_on_stub,
        fake_manifest = fake_manifest,
        fake_java_src = fake_java_src,
    )

def _test_contains_expected_native_providers(name):
    dummy_app_name = name + "_dummy_app_DO_NOT_USE"
    fake_deps_info = _make_deps_for_test(name = dummy_app_name + "_deps")
    android_binary_aosp_internal(
        name = dummy_app_name,
        manifest = ":" + fake_deps_info.fake_manifest.name,
        deps = [
            ":" + fake_deps_info.fake_cc_library_shared,
        ],
        srcs = [":" + fake_deps_info.fake_java_src.name],
    )

    android_binary_aosp_internal_providers_test(
        name = name,
        target_under_test = ":" + dummy_app_name,
        expected_so_files = [fake_deps_info.fake_cc_library_shared + ".so", "libc++.so"],
    )
    return name

def _test_handling_cc_stub_libraries(name):
    dummy_app_name = name + "_dummy_app_DO_NOT_USE"
    fake_deps_info = _make_deps_for_test(name = dummy_app_name + "_deps")
    android_binary_aosp_internal(
        name = dummy_app_name,
        manifest = ":" + fake_deps_info.fake_manifest.name,
        deps = [
            ":" + fake_deps_info.fake_cc_library_shared_depends_on_stub,
        ],
        srcs = [":" + fake_deps_info.fake_java_src.name],
    )

    android_binary_aosp_internal_providers_test(
        name = name,
        target_under_test = ":" + dummy_app_name,
        expected_so_files = [fake_deps_info.fake_cc_library_shared_depends_on_stub + ".so", "libc++.so"],
    )
    return name

def android_binary_aosp_internal_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _test_contains_expected_native_providers(name + "_test_contains_expected_native_providers"),
            _test_handling_cc_stub_libraries(name + "_test_handling_cc_stub_libraries"),
        ],
    )
