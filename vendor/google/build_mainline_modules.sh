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

# List of AOSP modules to build if TARGET_BUILD_APPS is not set.
#declare -gra MAINLINE_MODULES=(
#  "//packages/modules/adb/apex:com.android.adbd"
#)
#declare -grx TARGET_BUILD_APPS="${TARGET_BUILD_APPS:-${MAINLINE_MODULES[*]}}"
#declare -grx TARGET_BUILD_DENSITY="${TARGET_BUILD_DENSITY:-alldpi}"
#declare -grx TARGET_BUILD_TYPE="${TARGET_BUILD_TYPE:-release}"
#declare -grx TARGET_BUILD_VARIANT="${TARGET_BUILD_VARIANT:-user}"
#
#readonly -a PRODUCTS=(
#  "mainline_modules_arm"
#  "mainline_modules_arm64"
#  "mainline_modules_x86"
#  "mainline_modules_x86_64"
#)
#readonly -A CONFIG_TO_SUFFIX=(
#  ["build_for_pre_s"]=""
#  ["build_for_s_plus"]="_bundled"
#)
#readonly -a CONFIGS=("${!CONFIG_TO_SUFFIX[@]}")

BAZEL=build/bazel/bazel.sh

function main() {
  if [ ! -e "build/make/core/Makefile" ]; then
    echo "$0 must be run from the top of the Android source tree."
    exit 1
  fi
  "build/soong/soong_ui.bash" --build-mode --all-modules --dir="$(pwd)" bp2build USE_BAZEL_ANALYSIS=
  ${BAZEL} build //build/bazel/vendor/google:mainline_modules --config=bp2build
}

main
