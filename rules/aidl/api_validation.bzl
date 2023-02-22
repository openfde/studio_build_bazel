# Copyright (C) 2022 The Android Open Source Project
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

ApiValidationInfo = provider(
    "ApiValidationInfo contains info for validating aidl_interface's api",
    fields = [
        "enabled_langs",
    ],
)

def _api_validation_impl(ctx):
    for dep in ctx.attr.deps:
        api_validation_info = dep[ApiValidationInfo]
        if ctx.attr.enabled_langs != api_validation_info.enabled_langs:
            fail("{} does not enable all langs that are enabled by {}".format(
                dep.label,
                ctx.label,
            ))

    return [
        ApiValidationInfo(
            enabled_langs = ctx.attr.enabled_langs,
        ),
    ]

api_validation = rule(
    implementation = _api_validation_impl,
    attrs = {
        # TODO(b/246931147) Use hash_files and aidl_files to implement aidl_api
        "hash_files": attr.label_list(allow_files = True),
        "aidl_files": attr.label_list(allow_files = True),
        "deps": attr.label_list(),
        "enabled_langs": attr.string_list(),
    },
    provides = [ApiValidationInfo],
)
