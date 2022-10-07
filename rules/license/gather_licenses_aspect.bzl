# Copyright 2022 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
# https://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

"""Aspect for collecting LicenseInfo providers."""

load(
    "@rules_license//rules:providers.bzl",
    "LicenseInfo",
    "LicensesInfo",
)

def _add_dep_license(dep, licenses, transitive):
    if not type(dep) == "Target":
        return
    if LicenseInfo in dep:
        licenses.append(dep[LicenseInfo])
    if LicensesInfo in dep:
        license_list = dep[LicensesInfo].licenses
        if license_list:
            transitive.append(license_list)

def _gather_licenses_aspect_impl(target, ctx):
    licenses = []
    transitive = []
    for a in dir(ctx.rule.attr):
        if a.startswith("_"):
            continue
        value = getattr(ctx.rule.attr, a)
        if type(value) == "list":
            for item in value:
                _add_dep_license(item, licenses, transitive)
        else:
            _add_dep_license(value, licenses, transitive)

    return [LicensesInfo(licenses = depset(tuple(licenses), transitive = transitive))]

gather_licenses_aspect = aspect(
    doc = """Collects LicenseInfo providers into a single LicensesInfo provider.""",
    implementation = _gather_licenses_aspect_impl,
    attr_aspects = ["*"],
    apply_to_generating_rules = True,
    provides = [LicensesInfo],
)
