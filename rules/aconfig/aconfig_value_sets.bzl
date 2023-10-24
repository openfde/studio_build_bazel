# Copyright (C) 2023 The Android Open Source Project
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

"""Rule to support grouping of aconfig_value_set targets. """

load(":aconfig_value_set.bzl", "AconfigValueSetInfo")

def _aconfig_value_sets_rule_impl(ctx):
    result = {}
    for value_set in ctx.attr.value_sets:
        available_packages = value_set[AconfigValueSetInfo].available_packages
        for k, v in available_packages.items():
            if k in result:
                result[k].append(v)
            else:
                result[k] = [v]
    for k, v in result.items():
        if len(v) == 1:
            result[k] = v[0]
        else:
            result[k] = depset(transitive = result[k])
    return [
        AconfigValueSetInfo(
            available_packages = result,
        ),
    ]

aconfig_value_sets = rule(
    implementation = _aconfig_value_sets_rule_impl,
    attrs = {
        "value_sets": attr.label_list(mandatory = True, providers = [AconfigValueSetInfo]),
    },
    provides = [AconfigValueSetInfo],
)
