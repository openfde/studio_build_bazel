# Copyright 2025 - The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the',  help='License');
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an',  help='AS IS' BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

"""Rules for post-processing native binaries."""

load("@//build/bazel/toolchains/cc/linux_clang:debug.bzl", "GnuDebugInfo", "gen_gnu_debug_aspect")
load("@//build/bazel/toolchains/cc/mac_clang:dsym.bzl", "AppleDsymInfo", "gen_dsym_aspect")
load("@rules_cc//cc/common:debug_package_info.bzl", "DebugPackageInfo")

def _native_symbols_impl(ctx):
    symbol_files = []
    symbol_deps = []
    for binary_target in ctx.attr.srcs:
        if AppleDsymInfo in binary_target:
            symbol_files.append(binary_target[AppleDsymInfo].dsym_bundle)
        if OutputGroupInfo in binary_target and hasattr(binary_target[OutputGroupInfo], "pdb_file"):
            symbol_deps.append(binary_target[OutputGroupInfo].pdb_file)
        if GnuDebugInfo in binary_target:
            symbol_files.append(binary_target[GnuDebugInfo].debug_file)
        if DebugPackageInfo in binary_target and binary_target[DebugPackageInfo].dwp_file:
            symbol_files.append(binary_target[DebugPackageInfo].dwp_file)
    return DefaultInfo(files = depset(symbol_files, transitive = symbol_deps))

native_symbols = rule(
    implementation = _native_symbols_impl,
    doc = """Expose native symbols from providers and output groups.
    
    It relies on the binary rules and aspects to create those symbols.
    """,
    attrs = {
        "srcs": attr.label_list(
            doc = "The binary targets to inspect.",
            mandatory = True,
            allow_empty = False,
            aspects = [gen_dsym_aspect, gen_gnu_debug_aspect],
        ),
    },
)
