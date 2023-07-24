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

"""Helper utiltities for android_binary_aosp_internal/test.bzl."""

load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")
load("//build/bazel/rules/cc:cc_library_static.bzl", "cc_library_static")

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

def make_deps_for_test(name):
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

    # This is a stub cc library due to the existence of the stubs_symbol_file attr
    cc_library_shared(
        name = fake_cc_library_shared_stub,
        srcs = [fake_cc_src_stub.filename],
        deps = [":" + fake_cc_library_static],
        stubs_symbol_file = fake_stubs_symbol_file.filename,
    )

    # This library depends on the stub library above.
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
