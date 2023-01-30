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

load("@soong_injection//cc_toolchain:api_level_constants.bzl", "constants")
load("//build/bazel/platforms:platform_utils.bzl", "platforms")
load(":cc_library_common.bzl", "parse_sdk_version")

def min_api_for_arch(platform_utils):
    """min_api_for_arch returns the min_sdk_version that a given architecture supports

    Args:
        platform_utils (a platform_utils rule instance): access to platform_utils functions
    Returns:
        min_platform_api_level (str): the min_sdk_version that a given architecture supports
    """
    min_platform_api_level = None
    if platforms.is_target_arm(platform_utils):
        min_platform_api_level = constants.MinApiForArch["arm"]
    if platforms.is_target_arm64(platform_utils):
        min_platform_api_level = constants.MinApiForArch["arm64"]
    if platforms.is_target_x86(platform_utils):
        min_platform_api_level = constants.MinApiForArch["x86"]
    if platforms.is_target_x86_64(platform_utils):
        min_platform_api_level = constants.MinApiForArch["x86_64"]
    return parse_sdk_version(min_platform_api_level)
