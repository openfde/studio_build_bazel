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
"""Constants and utility functions relating to Java versions and how they map to SDK versions.
"""

# All available java versions
_JAVA_VERSIONS = [7, 8, 9, 11, 17]

def _compatible_java_versions_for_api_level(api_level_string):
    """Returns all possible java versions that can be used at the given api level."""
    if api_level_string == "current":
        return [7, 8, 9, 11, 17]
    api_level = int(api_level_string)
    if api_level <= 23:
        return [7]
    if api_level <= 29:
        return [7, 8]
    if api_level <= 31:
        return [7, 8, 9]
    if api_level <= 33:
        return [7, 8, 9, 11]
    return [7, 8, 9, 11, 17]

versions = struct(
    JAVA_VERSIONS = _JAVA_VERSIONS,
    compatible_java_versions_for_api_level = _compatible_java_versions_for_api_level,
)
