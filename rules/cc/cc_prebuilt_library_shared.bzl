"""
Copyright (C) 2021 The Android Open Source Project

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

load(":cc_library_common.bzl", "CcSanitizerLibraryInfo")

def cc_prebuilt_library_shared(
        name,
        shared_library,
        alwayslink = None,
        **kwargs):
    "Bazel macro to correspond with the *_cc_prebuilt_library_shared Soong module types"

    base_name = name + "_base"
    native.cc_import(
        name = base_name,
        shared_library = shared_library,
        alwayslink = alwayslink,
        **kwargs
    )
    _cc_prebuilt_library_shared_sanitizer_proxy(
        name = name,
        src = base_name,
    )

    alwayslink_name = name + "_alwayslink"
    alwayslink_base_name = alwayslink_name + "_base"
    native.cc_import(
        name = alwayslink_base_name,
        shared_library = shared_library,
        alwayslink = True,
        **kwargs
    )
    _cc_prebuilt_library_shared_sanitizer_proxy(
        name = alwayslink_name,
        src = alwayslink_base_name,
    )

def _cc_prebuilt_library_shared_sanitizer_proxy_impl(ctx):
    return [
        ctx.attr.src[DefaultInfo],
        ctx.attr.src[CcInfo],
        CcSanitizerLibraryInfo(ubsan_enabled = False),
    ]

_cc_prebuilt_library_shared_sanitizer_proxy = rule(
    implementation = _cc_prebuilt_library_shared_sanitizer_proxy_impl,
    attrs = {
        "src": attr.label(
            mandatory = True,
            doc = "The prebuilt to proxy",
        ),
    },
    provides = [CcInfo],
)
