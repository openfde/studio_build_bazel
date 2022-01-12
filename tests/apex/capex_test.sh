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

apex_filepath=$1

# Test compressed apex file contains file "original_apex"
function test_original_apex_in_capex() {
  echo $apex_filepath
  echo $(rlocation bazel_tools/tools/zip/zipper/zipper)

  if [ "${apex_filepath: -6}" != ".capex" ]; then
    echo "@apex_filepath is not compressed apex file."
    exit 1
  fi

  $(rlocation bazel_tools/tools/zip/zipper/zipper) v $apex_filepath | grep original_apex
  if [ $? -ne 0 ]; then
    echo "Failed to find file original_apex in @apex_filepath"
    exit 1
  fi
}

test_original_apex_in_capex

echo "Passed all test cases."


