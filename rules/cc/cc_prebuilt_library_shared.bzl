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

#load(":cc_library_common.bzl", "create_cc_prebuilt_library_info")

def cc_prebuilt_library_shared(
        name,
        shared_library,
        alwayslink = None,
        export_includes = [],  # @unused
        export_system_includes = [],  # @unused
        **kwargs):
    "Bazel macro to correspond with the *_cc_prebuilt_library_shared Soong module types"

    native.cc_import(
        name = name,
        shared_library = shared_library,
        alwayslink = alwayslink,
        **kwargs
    )

"""
def _cc_prebuilt_library_shared(ctx):
    #cc_info = create_cc_prebuilt_library_info(ctx, ctx.attr.shared_library.files)
    return [DefaultInfo(files = ctx.attr.shared_library.files), ]#cc_info, ] # TODO

cc_prebuilt_library_shared_ = rule(
    implementation = _cc_prebuilt_library_shared,
    attrs = dict(
        shared_library = attr.label(
            mandatory = True,
            allow_single_file = [".so"],
        ),
        export_includes = attr.string_list(),
        export_system_includes = attr.string_list(),
        _platform_utils = attr.label(default = Label("//build/bazel/platforms:platform_utils")),
    ),
    toolchains = ["//prebuilts/clang/host/linux-x86:nocrt_toolchain"],
)
"""
