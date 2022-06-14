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

# Child rule
CcApiHeaderInfo = provider(
    fields = ["name", "include_dir"]
)

def _cc_api_header_impl(ctx):
    return [CcApiHeaderInfo(
        name=ctx.label.name,
        include_dir=ctx.attr.include_dir,
)]

cc_api_headers = rule(
    implementation = _cc_api_header_impl,
    attrs = {
        "include_dir": attr.string(mandatory=True),
    }
)

# User defined transition
def _arch_transition_impl(settings, attr):
    return {
        "arm": {
            "//command_line_option:platforms": "//build/bazel/platforms/standalone:android_arm",
        },
        "arm64": {
            "//command_line_option:platforms": "//build/bazel/platforms/standalone:android_arm64",
        },
    }

arch_transition = transition(
    implementation = _arch_transition_impl,
    inputs = [],
    outputs = [
        "//command_line_option:platforms",
    ],
)

# Parent rule
def _cc_api_contribution_impl(ctx):
    for arch in ctx.split_attr.hdrs:
        split_hdrs = ctx.split_attr.hdrs[arch]
        for split_hdr in split_hdrs:
            provider = split_hdr[CcApiHeaderInfo]
            print(arch, provider.name, provider.include_dir)

cc_api_contribution = rule(
    implementation = _cc_api_contribution_impl,
    attrs = {
        "hdrs": attr.label_list(
            mandatory = False,
            cfg = arch_transition,
            providers = [CcApiHeaderInfo],
        ),
        "_allowlist_function_transition": attr.label(
            default = "@bazel_tools//tools/allowlists/function_transition_allowlist",
            doc = "Allow arch transition.",
        ),
    }
)
