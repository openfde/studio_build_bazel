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

CFI_FEATURE = "android_cfi"
ANTI_CFI_FEATURE = "-" + CFI_FEATURE

# This propagates CFI enablement and disablement down the dependency graph
def apply_cfi(features, old_cli_features):
    new_cli_features = list(old_cli_features)

    # Counterintuitive though it may be, we propagate not only the enablement
    # of CFI down the dependency graph, but also its disablement
    if CFI_FEATURE in features:
        if CFI_FEATURE not in old_cli_features:
            new_cli_features.append(CFI_FEATURE)
        if ANTI_CFI_FEATURE in old_cli_features:
            new_cli_features.remove(ANTI_CFI_FEATURE)
    else:
        if ANTI_CFI_FEATURE not in old_cli_features:
            new_cli_features.append(ANTI_CFI_FEATURE)
        if CFI_FEATURE in old_cli_features:
            new_cli_features.remove(CFI_FEATURE)

    return new_cli_features

# Since CFI is only propagated down static deps, we use this transition to
# remove it from shared deps that it's added to. It is also used to prevent
# stub libraries from having two configurations for the same dependency.
def apply_drop_cfi(old_cli_features):
    new_cli_features = list(old_cli_features)
    if CFI_FEATURE in old_cli_features:
        new_cli_features.remove(CFI_FEATURE)
    if ANTI_CFI_FEATURE not in old_cli_features:
        new_cli_features.append(ANTI_CFI_FEATURE)
    return new_cli_features
