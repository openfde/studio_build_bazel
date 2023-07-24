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

"""Analysis tests for android_binary_aosp_internal."""

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load("//build/bazel/rules/android/android_binary_aosp_internal:rule.bzl", "android_binary_aosp_internal")
load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")
load("//build/bazel/rules/cc:cc_stub_library.bzl", "cc_stub_library_shared")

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
        "AndroidBinaryNativeLibsInfo provider not in the built target.",
    )

    returned_filename_list = []
    for lib_depset in target[AndroidBinaryNativeLibsInfo].native_libs.values():
        returned_filename_list.extend([lib.basename for lib in lib_depset.to_list()])
    returned_filename_list = sorted(returned_filename_list)
    expected_filename_list = sorted(ctx.attr.expected_so_files)

    # Check that the expected list of filenames is exactly the same as the provider's list of filenames.
    asserts.equals(
        env,
        expected_filename_list,
        returned_filename_list,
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

def _make_fake_cc_library_shared(name, **kwargs):
    """Creates a mock JNI cc_library_shared target for testing.

    Args:
        name: Name of the target
        **kwargs: dict of extra attributes to add to the target

    Returns:
        Name (str) of the target
    """

    fake_cc_src = _make_fake_file(name + "_fake_cc_src_DO_NOT_USE", extension = ".cc")
    cc_library_shared(
        name = name,
        srcs = [fake_cc_src.filename],
        **dict(kwargs)
    )

    return name

def _make_fake_cc_stub_library_shared(name, **kwargs):
    """Creates a mock cc_stub_library_shared target for testing.

    Args:
        name: Name of the target
        **kwargs: dict of extra attributes to add to the target

    Returns:
        Name (str) of the target
    """
    stubs_symbol_file = kwargs.pop("stubs_symbol_file", "")
    source_library_label = kwargs.pop("source_library_label", "")
    version = kwargs.pop("version", "42")
    export_includes = kwargs.pop("export_includes", [])
    soname = kwargs.pop("soname", "libfoo.so")
    deps = kwargs.pop("deps", [])
    target_compatible_with = kwargs.pop("target_compatible_with", [])
    features = kwargs.pop("features", [])
    tags = kwargs.pop("tags", [])
    cc_stub_library_shared(
        name = name,
        stubs_symbol_file = stubs_symbol_file,
        source_library_label = source_library_label,
        version = version,
        export_includes = export_includes,
        soname = soname,
        deps = deps,
        target_compatible_with = target_compatible_with,
        features = features,
        tags = tags,
        **dict(kwargs)
    )
    return name

def _test_contains_expected_providers_and_files(name):
    dummy_app_name = name + "_dummy_app_DO_NOT_USE"

    fake_java_src = _make_fake_file(name + "fake_java_src", extension = ".java")
    fake_manifest = _make_fake_file(name + "_AndroidManifest", extension = ".xml")
    fake_map_txt = _make_fake_file(name + "_fake_map", extension = ".map.txt")
    fake_cc_library_shared_with_map_txt = _make_fake_cc_library_shared(
        name = name + "_fake_cc_library_with_map_txt",
        stubs_symbol_file = fake_map_txt.filename,
    )
    fake_cc_stub_library_shared = _make_fake_cc_stub_library_shared(
        name = name + "_fake_cc_stub_library",
        stubs_symbol_file = fake_map_txt.filename,
        source_library_label = ":" + fake_cc_library_shared_with_map_txt,
    )
    fake_cc_library_shared = _make_fake_cc_library_shared(
        name = name + "_fake_cc_library",
        dynamic_deps = [":" + fake_cc_library_shared_with_map_txt, ":" + fake_cc_stub_library_shared],
    )

    android_binary_aosp_internal(
        name = dummy_app_name,
        manifest = fake_manifest.filename,
        deps = [
            ":" + fake_cc_library_shared,
        ],
        srcs = [":" + fake_java_src.name],
    )

    android_binary_aosp_internal_providers_test(
        name = name,
        target_under_test = ":" + dummy_app_name,
        # Note: test currently fails because it expects the library with a map.txt in the so list,
        # but it gets filtered out due to CcStubSharedLibraryInfo.has_stubs == True.
        # TODO(b/266095712): need to clarify this behavior.
        expected_so_files = ["libc++.so", fake_cc_library_shared + ".so", fake_cc_library_shared_with_map_txt + ".so"],
    )
    return name

def android_binary_aosp_internal_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _test_contains_expected_providers_and_files(name + "_test_contains_expected_providers_and_files"),
        ],
    )
