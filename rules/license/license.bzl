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

# Rules for declaring Android licenses used by a package.
# See: go/license-checking-v2

load("@rules_license//rules:license.bzl", "license")

_special_licenses = {
    "legacy_by_exception_only": "@rules_license//licenses/generic:by_exception_only",
    "legacy_notice": "@rules_license//licenses/generic:notice",
    "legacy_permissive": "@rules_license//licenses/generic:permissive",
    "legacy_unencumbered": "@rules_license//licenses/generic:unencumbered",
    "SPDX-license-identifier-BSD": "//build/bazel/rules/license:BSD",
    "SPDX-license-identifier-CC-BY": "//build/bazel/rules/license:CC-BY",
    "SPDX-license-identifier-CDDL": "//build/bazel/rules/license:CDDL",
    "SPDX-license-identifier-EPL": "//build/bazel/rules/license:EPL",
    "SPDX-license-identifier-GPL": "//build/bazel/rules/license:GPL",
    "SPDX-license-identifier-GFDL": "//build/bazel/rules/license:GFDL",
    "SPDX-license-identifier-LGPL": "//build/bazel/rules/license:LGPL",
    "SPDX-license-identifier-MPL": "//build/bazel/rules/license:MPL",
    "SPDX-license-identifier-OFL": "//build/bazel/rules/license:OFL",
    "SPDX-license-identifier-Unicode-DFS": "//build/bazel/rules/license:Unicode-DFS",
}
_spdx_license_prefix = "SPDX-license-identifier-"
_spdx_package = "@rules_license//licenses/spdx:"

def _remap_license_kind(license_kind):
    # In bazel license kind is a label. First, try to handle
    # Android-specifi license kinds and SPDX ones that are not defined
    # in the standard SPDX package.
    if license_kind in _special_licenses:
        return _special_licenses[license_kind]

    # Assume that the rest of the SPDX licenses are defined the standard
    # SPDX license package.
    if license_kind.startswith(_spdx_license_prefix):
        return _spdx_package + license_kind.removeprefix(_spdx_license_prefix)

    # Last resort.
    return license_kind

# buildifier: disable=function-docstring-args
def android_license(
        name,
        license_text = "LICENSE",
        visibility = ["//visibility:public"],
        license_kinds = None,
        copyright_notice = None,
        package_name = None,
        tags = []):
    """Wrapper for license rule.

    Args:
      name: str target name.
      license_text: str Filename of the license file
      visibility: list(label) visibility spec
      license_kinds: list(text) list of license_kind targets.
      copyright_notice: str Copyright notice associated with this package.
      package_name : str A human readable name identifying this package. This
                     may be used to produce an index of OSS packages used by
                     an application.
      tags: list(str) tags applied to the rule
    """

    license(
        name = name,
        license_kinds = [_remap_license_kind(x) for x in license_kinds],
        license_text = license_text,
        copyright_notice = copyright_notice,
        package_name = package_name,
        applicable_licenses = [],
        visibility = visibility,
        tags = tags,
    )
