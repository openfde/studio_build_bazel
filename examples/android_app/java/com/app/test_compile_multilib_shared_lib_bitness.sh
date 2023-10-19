#!/bin/bash
#
# Copyright 2023 Google Inc. All rights reserved.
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

set -euo pipefail

# This test asserts that the apps under test have the right variant of jni libs
# (32 or 64)
# It accepts 2N args
# 1. Odd element: Name of the app
# 2. Even element: Expected JNI lib paths in the app (comma separated)
#
# e.g. `app_foo lib/x86/foo.so,lib/x86_64/foo.so app_bar lib/x86/bar.so`

while [ "$#" -gt 0 ]; do
  app_name="$1"
  expected_libs=$(echo "$2" | tr ',' ' ') # foo.so,bar.so --> foo.so bar.so
  shift 2
  unsigned_apk=$(find ${RUNFILES_DIR} -name ${app_name}*_unsigned.apk)
  actual_libs=$(unzip -Z1 ${unsigned_apk} | grep .so$ | sort | tr ' ' '\n')

  # Compare sha's instead of string value due to a cryptic error where bash
  # was claiming that two strings were not equal even though their sha's were the
  # same.
  actual_libs_sha=$(echo ${actual_libs} | /usr/bin/shasum)
  expected_libs_sha=$(echo ${expected_libs} | /usr/bin/shasum)

  if [[ ${actual_libs_sha} != ${expected_libs_sha} ]]; then
    echo JNI mismatch in app: ${app_name}
    echo Expected: ${expected_libs}
    echo Actual: ${actual_libs}
    exit 1
  fi
done
