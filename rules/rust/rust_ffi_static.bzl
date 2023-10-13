# Copyright (C) 2021 The Android Open Source Project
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

"""
rust_ffi_static macro wraps the include paths to cc headers with the generated
rust staticlib
"""

load("@rules_rust//rust:defs.bzl", "rust_static_library")
load("//build/bazel/rules/cc:cc_prebuilt_library_static.bzl", "cc_prebuilt_library_static")

def rust_ffi_static(
        name,
        srcs,
        crate_name,
        edition,
        rustc_env,
        deps,
        export_includes,
        target_compatible_with = []):
    rust_static_library(
        name = name + "_rust_staticlib",
        srcs = srcs,
        crate_name = crate_name,
        edition = edition,
        rustc_env = rustc_env,
        deps = deps,
        target_compatible_with = target_compatible_with,
    )

    # TODO: b/305274034 - remove cc_prebuilt_library_static if we can
    # add includes to rust_ffi_static
    cc_prebuilt_library_static(
        name = "librustc_demangle_static",
        export_includes = export_includes,
        static_library = name + "_rust_staticlib",
        target_compatible_with = target_compatible_with,
    )
