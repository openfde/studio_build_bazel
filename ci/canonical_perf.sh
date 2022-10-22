#!/bin/bash -e
#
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
# Gather and print top-line performance metrics for the android build
#

readonly log_dir=$1
if [[ ! $log_dir ]] ; then
  echo usage: canonical_perf.sh LOG_DIR
  echo Must be run from root of tree.
  echo LOG_DIR directory should be outside of tree, including not in out/,
  echo because the whole tree will be cleaned during testing.
  exit 1
fi

readonly run_soong=true
readonly run_mixed=true
readonly run_mixed_dev=false

# Pretty print the results

function pretty() {
    python3 - "$1" <<END
import csv
import statistics
import sys

NA = "--:--"

CLEAN = "<clean>"
EMPTY = "<empty>"

NO_OP = "no-op"
CREATE_UNUSED = "bionic/unreferenced.txt create"
TOUCH_ANDROID_BP = "root Android.bp touch"
TOUCH_STDIO = "stdio.cpp touch"
TOUCH_ADBD = "adbd main.cpp touch"
TOUCH_VIEW = "View.java touch"

LEGACY = "legacy"
MIXED_PROD = "mixed_prod"
BUILD_TYPES = [LEGACY, MIXED_PROD]

MEASUREMENTS = [
    (CLEAN, "Clean full build"),
    (EMPTY, "No-op droid build"),
    (CREATE_UNUSED, "Adding an unreferenced file"),
    (TOUCH_ANDROID_BP, "Touch an Android.bp"),
    (TOUCH_STDIO, "Touch stdio.cpp"),
    (TOUCH_ADBD, "Touch adbd main.cpp"),
    (TOUCH_VIEW, "Touch View.java"),
]

LABELS = dict(MEASUREMENTS)
MEASUREMENTS = [x[0] for x in MEASUREMENTS]

times = {}
with open(sys.argv[1]) as f:
  for line in csv.DictReader(f):
    if line["run"] != "0":
      continue
    if line["build_result"] != "SUCCESS":
      print(f"Warning: build FAILED: {line['description']} / {line['build_type']}")
    key = (line["description"], line["build_type"])
    times.setdefault(key, []).append(line["time"])

# Split the no-op into clean and stabilized no-op incremental
for build_type in BUILD_TYPES:
  noop = times.get((NO_OP, build_type))
  if noop:
      times[(CLEAN, build_type)] = [noop[0]]
      times[(EMPTY, build_type)] = noop[2:]

def time(build_type):
  s = times.get((description, build_type), [NA])[0]
  if s.startswith("0:"):
    s = s[2:]
  if s.startswith("0"):
    s = s[1:]
  if s.find(".") > 0:
    return s[0:s.find(".")]
  else:
    return s

if False:
  for k in times.keys():
    print()
    print(k)
    for v in times[k]:
      print("  " + str(v))

print(f"{'':50} {'Soong-only':20} {'Mixed':20}")
for description in MEASUREMENTS:
  line = f"{LABELS[description]:50}"
  for build_type in BUILD_TYPES:
    line += f" {time(build_type):20}"
  print(line)
END
}

if false ; then
  pretty "$log_dir/summary.csv"
  exit
fi

function clean_tree() {
  m clean
  rm -rf out
}

source build/envsetup.sh

# TODO: Switch to oriole when it works
if [[ -e vendor/google/build ]] ;
then
  export TARGET_PRODUCT=cf_x86_64_phone
else
  export TARGET_PRODUCT=aosp_cf_x86_64_phone
fi

export TARET_BUILD_VARIANT=eng

rm -f "$log_dir/summary.csv"


function run()
{
  local -r bazel_mode="${1:-}"

  # Clear the cache by doing a build. There are probably better ways of clearing the
  # cache, but this does reduce the variance of the first full build.
  # clean_tree
  date
  # m

  # Droid Builds
  # ------------
  # 0 = Clean full build
  # 0 0 = No-op droid build
  # Touch root Android.bp
  # Adding an unreferenced file to the source tree and build
  clean_tree
  date
  # shellcheck disable=SC2086
  ./build/bazel/ci/incremental_build.py -r 0 $bazel_mode --log-dir="$log_dir" --repo-diff-exit \
  -c 0 0 0 "root Android.bp" unreferenced.txt  -- droid

  # Touch stdio.cpp
  date
  # shellcheck disable=SC2086
  ./build/bazel/ci/incremental_build.py -r 0 $bazel_mode --log-dir="$log_dir" --repo-diff-exit \
  -c stdio.cpp -- libc

  # Touch adbd
  date
  # shellcheck disable=SC2086
  ./build/bazel/ci/incremental_build.py -r 0 $bazel_mode --log-dir="$log_dir" --repo-diff-exit \
  -c adbd -- adbd

  # Touch View.java
  date
  # shellcheck disable=SC2086
  ./build/bazel/ci/incremental_build.py -r 0 $bazel_mode --log-dir="$log_dir" --repo-diff-exit \
  -c View.java -- framework

  pretty "$log_dir/summary.csv"
}

if $run_soong ; then
  run
fi

if $run_mixed ; then
  run --bazel-mode
fi

if $run_mixed_dev ; then
  run --bazel-mode-dev
fi

pretty "$log_dir/summary.csv"
