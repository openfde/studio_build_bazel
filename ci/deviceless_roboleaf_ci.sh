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

# A script to generate an Atest Bazel workspace for execution on the Android CI.

# Exit immediately on failures and disallow undefined variables.
set -euo pipefail
# List commands as they are executed. This helps debug the error
# if the script exits mid-way through.
set -x

function check_env_var()
{
  if [ ! -n "${!1}" ] ; then
    echo "Necessary environment variable ${1} missing, exiting."
    exit 1
  fi
}

# Check for necessary environment variables.
check_env_var "ANDROID_BUILD_TOP"
check_env_var "TARGET_PRODUCT"
check_env_var "TARGET_BUILD_VARIANT"

function get_build_var()
{
  (${ANDROID_BUILD_TOP}/build/soong/soong_ui.bash --dumpvar-mode --abs $1)
}

out=$(get_build_var PRODUCT_OUT)

# ANDROID_BUILD_TOP is deprecated, so don't use it throughout the script.
# But if someone sets it, we'll respect it.
cd ${ANDROID_BUILD_TOP:-.}

# Use the versioned Python binaries in prebuilts/ for a reproducible
# build with minimal reliance on host tools. Add build/bazel/bin to PATH since
# atest needs 'b'
export PATH=`pwd`/prebuilts/build-tools/path/linux-x86:`pwd`/build/bazel/bin:${PATH}

export \
  ANDROID_PRODUCT_OUT=${out} \
  OUT=${out} \
  ANDROID_HOST_OUT=$(get_build_var HOST_OUT) \
  ANDROID_TARGET_OUT_TESTCASES=$(get_build_var TARGET_OUT_TESTCASES)

build/soong/soong_ui.bash --make-mode bp2build

build/soong/soong_ui.bash --make-mode atest

${OUT_DIR}/host/linux-x86/bin/atest-dev \
  --host \
  --roboleaf-mode=dev \
  --bazel-arg=--google_default_credentials=true \
  --bazel-arg=--noremote_upload_local_results \
  --bazel-arg=--remote_cache=grpcs://remotebuildexecution.googleapis.com \
  --bazel-arg=--remote_instance_name=projects/android-build-farm/instances/default_instance \
  --bazel-arg=--bes_backend=buildeventservice-pa.googleapis.com \
  --bazel-arg=--project_id=android-build-farm \
  --bazel-arg=--bes_results_url=http://sponge2/ \
  --bazel-arg=--bes_keywords=android-test-storage \
  --bazel-arg=--build_metadata=ab_target=unit_tests_x86_64-trunk_staging \
  --bazel-arg=--build_metadata=ab_branch=git_main \
  --bazel-arg=--bes_results_url=http://ab/tests/bazel/ \
  HelloWorldHostTest \
  sysprop_test
