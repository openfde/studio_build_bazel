#!/bin/bash

# Copyright (C) 2022 The Android Open Source Project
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
#
set -xeuo pipefail

readonly arg_aab_filepath=$1

readonly ZIPPER=$(rlocation bazel_tools/tools/zip/zipper/zipper)
readonly -a AAB_FILES=(
  "BundleConfig.pb"
  "base/apex.pb"
  "base/apex/arm64-v8a.armeabi-v7a.build_info.pb"
  "base/apex/arm64-v8a.armeabi-v7a.img"
  "base/apex/arm64-v8a.build_info.pb"
  "base/apex/arm64-v8a.img"
  "base/apex/armeabi-v7a.build_info.pb"
  "base/apex/armeabi-v7a.img"
  "base/apex/x86.build_info.pb"
  "base/apex/x86.img"
  "base/apex/x86_64.build_info.pb"
  "base/apex/x86_64.img"
  "base/apex/x86_64.x86.build_info.pb"
  "base/apex/x86_64.x86.img"
  "base/manifest/AndroidManifest.xml"
  "base/root/apex_manifest.pb"
)

# Check if .aab file contains specified files
function aab_contains_files() {
  local aab_filepath=$1
  shift
  local expected_files=("$@")
  local aab_entries=$($ZIPPER v "$aab_filepath")
  for file in "${expected_files[@]}"; do
    if ! echo -e "$aab_entries" | grep "$file"; then
      echo "Failed to find file $file in $aab_filepath"
      exit 1
    fi
  done
}

# Test .aab file contains required files
function test_aab_contains_required_files() {
  if [ "${arg_aab_filepath: -4}" != ".aab" ]; then
    echo "@arg_aab_filepath does not have .aab as extension."
    exit 1
  fi
  aab_contains_files "$arg_aab_filepath" "${AAB_FILES[@]}"
}

test_aab_contains_required_files

echo "Passed all test cases."
