#!/bin/bash -eu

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
#
# Verifies mixed build CUJs, e.g. when a build is rerun without any changes,
# a quick null build should ensue.
#
# This verification script is designed to be used for continuous integration
# tests, though may also be used for manual developer verification.
# Note this script assumes PWD is the root of source tree.

readonly mypath=$(realpath "$0")
declare quiet=
declare -i TOTAL_RUN=3
declare -a TARGETS=(droid dist)

function loop_n {
  if [[ ! -d 'out' ]]; then
    echo '0'
  else
    local -r n=$(find out -maxdepth 1 -name 'loop-*.log' | sed -E "s/.*-([0-9]+)\.log$/\1/" | sort -n -r | head -n 1)
    if [[ -z $n ]]; then
      echo '1'
    else
      echo "$n"
    fi
  fi
}

function show_spinner {
  local -r chars="-/|\\"
  local i=0
  while read -r; do
    printf "\b%s" "${chars:i++%${#chars}:1}"
  done
  printf "\bDONE\n"
}

function output {
  if [[ -n $quiet ]]; then
    show_spinner
  else
    cat
  fi
}

function count_explanations {
  grep '^ninja explain:' "$1" | grep -c -v "^ninja explain: edge with output .\+ is a phony output, so is always dirty$"
}

function summarize {
  local -r run=$1
  local -r log_file=$2
  # Verify there are artifacts under the out directory that originated from bazel.
  echo "Verifying OUT_DIR contains bazel-out..."
  if find out/ -type d -name bazel-out &>/dev/null; then
    echo "bazel-out found."
  else
    echo "bazel-out not found. This may indicate that mixed builds are silently not running."
    exit 1
  fi
  if [[ -n $quiet ]]; then
    # display time information on console
    tail -n 3 "$log_file"
  fi
  local -r explanations=$(count_explanations "$log_file")
  if [[ $explanations -eq 0 ]]; then
    echo "Build #$run was a NULL build"
  else
    echo "Build #$run was a NON-NULL build, ninja explanations count = $explanations"
    if [[ $run -eq $TOTAL_RUN ]]; then
      echo "... instead of an expected a NULL build"
      exit 1
    fi
  fi
}

function build_once {
  local -r run=$1
  local -r log_file=$2
  # note the last run is a ninja dry run: this is to facilitate rerun to debug
  mkdir -p out && touch "$log_file"
  echo "Build #$run...(see $log_file)......................................................"
  local ninja_args
  if [[ $run -eq $TOTAL_RUN ]]; then
    echo "DRY RUN"
    ninja_args='-d explain -n'
  else
    ninja_args='-d explain'
  fi
  (time build/soong/soong_ui.bash \
    --make-mode \
    --mk-metrics \
    NINJA_ARGS="$ninja_args" \
    TARGET_BUILD_VARIANT=userdebug \
    TARGET_PRODUCT=aosp_coral \
    USE_BAZEL_ANALYSIS=1 \
    "${TARGETS[@]}" \
    DIST_DIR="$DIST_DIR") 2>&1 | tee "$log_file" | output
  local -r exitStatus="${PIPESTATUS[0]}"
  if [[ $exitStatus -ne 0 ]]; then
    echo "FAILED with exit code $exitStatus"
    exit "$exitStatus"
  fi
  summarize "$run" "$log_file"
}

function usage {
  cat <<EOF >&2
Usage: $mypath [-n TOTAL_RUN] [-q] [TARGET1 [TARGET2 [ ...]]]
  -n: The total number of runs to be made.
      Defaults to $TOTAL_RUN.
      The last (i.e. the n-th) build is expected to be a null build (i.e. no-op)
  -q: Quiet. Console output will be suppressed.
EOF
  exit 1
}

while getopts "n:q" o; do
  case "${o}" in
  n) TOTAL_RUN=${OPTARG} ;;
  q) quiet=true ;;
  *) usage ;;
  esac
done
shift $((OPTIND - 1))
if [[ $# -gt 0 ]]; then
  IFS=" " read -r -a TARGETS <<< "$@"
fi

if [[ $TOTAL_RUN -lt 1 ]]; then
  exit 1
  echo "Must have at least 1 run"
fi
if [[ -z ${DIST_DIR+x} ]]; then
  echo "DIST_DIR not set. Using out/dist. This should only be used for manual developer testing."
  DIST_DIR="out/dist"
fi

declare -i PREV_LOOP
PREV_LOOP="$(loop_n)"
if [[ $PREV_LOOP -ge TOTAL_RUN ]]; then
  echo "Build has already been run $PREV_LOOP times. Repeating only once."
  TOTAL_RUN=$((PREV_LOOP+1))
fi
for ((RUN = 1 + PREV_LOOP; RUN <= TOTAL_RUN; RUN++)); do
  build_once "$RUN" "out/loop-$RUN.log"
done
