#!/usr/bin/env bash

# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#       http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# Exit immediately on failures and disallow undefined variables.
set -euo pipefail
# List commands as they are executed. This helps debug the error
# if the script exits mid-way through.
set -x

# ANDROID_BUILD_TOP is deprecated, so don't use it throughout the script.
# But if someone sets it, we'll respect it.
cd ${ANDROID_BUILD_TOP:-.}

# Use the versioned Python binaries in prebuilts/ for a reproducible
# build with minimal reliance on host tools. Add build/bazel/bin to PATH since
# atest needs 'b'
export PATH=`pwd`/build/bazel/bin:${PATH}

b test \
  --google_default_credentials=true \
  --noremote_upload_local_results \
  --remote_cache=grpcs://remotebuildexecution.googleapis.com \
  --remote_instance_name=projects/android-build-farm/instances/default_instance \
  --bes_backend=buildeventservice-pa.googleapis.com \
  --project_id=android-build-farm \
  --bes_results_url=http://sponge2/ \
  --bes_keywords=android-test-storage \
  --build_metadata=ab_target=unit_tests_x86_64-trunk_staging \
  --build_metadata=ab_branch=git_main \
  --bes_results_url=http://ab/tests/bazel/ \
  //build/bazel/tests/deviceless:deviceless_ci
