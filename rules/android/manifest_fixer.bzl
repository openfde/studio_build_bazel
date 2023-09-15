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

load("//build/bazel/rules/common:api.bzl", "api")

# TODO: b/300916781 - In Soong this also returns true when the module is an MTS test.
def _should_return_final_or_future_int(target_sdk_version, platform_sdk_final, has_unbundled_build_apps):
    if platform_sdk_final:
        return False
    return api.is_preview(target_sdk_version) and has_unbundled_build_apps

# Starlark implementation of TargetSdkVersionForManifestFixer from build/soong/java/android_manifest.go
def _target_sdk_version_for_manifest_fixer(target_sdk_version, platform_sdk_final, has_unbundled_build_apps):
    if _should_return_final_or_future_int(target_sdk_version, platform_sdk_final, has_unbundled_build_apps):
        return str(api.FUTURE_API_LEVEL)
    return api.effective_version_string(target_sdk_version)

def _fix(
        ctx,
        manifest_fixer,
        in_manifest,
        out_manifest,
        mnemonic = "FixAndroidManifest",
        test_only = None,
        min_sdk_version = None,
        target_sdk_version = None):
    args = ctx.actions.args()
    if test_only:
        args.add("--test-only")
    if min_sdk_version:
        args.add("--minSdkVersion", min_sdk_version)
    if target_sdk_version:
        args.add("--targetSdkVersion", target_sdk_version)
    if min_sdk_version or target_sdk_version:
        args.add("--raise-min-sdk-version")
    args.add(in_manifest)
    args.add(out_manifest)
    ctx.actions.run(
        inputs = [in_manifest],
        outputs = [out_manifest],
        executable = manifest_fixer,
        arguments = [args],
        mnemonic = mnemonic,
    )

manifest_fixer = struct(
    fix = _fix,
    target_sdk_version_for_manifest_fixer = _target_sdk_version_for_manifest_fixer,
    maybe_override_min_sdk_version = _maybe_override_min_sdk_version,
)
