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

perf_file=$1
if [[ ! $perf_file ]] ; then
  echo usage: canonical_perf.sh CSV_OUTPUT_FILE
  echo Must be run from root of tree.
  echo CSV_OUTPUT_FILE file should be outside of tree, including not in out/, because
  echo the whole tree will be cleaned during testing.
  exit 1
fi

run_soong=true
run_mixed=true

# Pretty print the results

function pretty() {
    python3 - $1 <<END
import csv
import statistics
import sys

NA = "--:--"

CLEAN = "<clean>"
EMPTY = "<empty>"

NO_OP = "no-op"
CREATE_UNUSED = "create bionic/test.txt"
TOUCH_ANDROID_BP = "touch Android.bp"
TOUCH_STDIO = "touch bionic/libc/stdio/stdio.cpp"
TOUCH_ADBD = "touch packages/modules/adb/daemon/main.cpp"
TOUCH_VIEW = "touch frameworks/base/core/java/android/view/View.java"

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
  pretty $perf_file
  exit
fi

function clean_tree() {
  repo forall -p -c git reset --force
  repo forall -p -c git clean --force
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

rm -f $perf_file


function run()
{
  local bazel_mode=$1

  # Clear the cache by doing a build. There are probably better ways of clearing the
  # cache, but this does reduce the variance of the first full build.
  clean_tree
  date
  m

  # Droid Builds
  # ------------
  # 0 Clean full build
  # 0 0 No-op droid build
  # 1 Touch Android.bp
  # 9 Adding an unreferenced file to the source tree and build
  clean_tree
  date
  ./build/bazel/ci/incremental_build.py -c 0 0 0 1 9 $bazel_mode --skip-repo-status droid

  # Touch stdio.cpp
  date
  ./build/bazel/ci/incremental_build.py -c 17 $bazel_mode --skip-repo-status libc

  # Touch adbd
  date
  ./build/bazel/ci/incremental_build.py -c 18 $bazel_mode --skip-repo-status adbd

  # Touch View.java
  date
  ./build/bazel/ci/incremental_build.py -c 19 $bazel_mode --skip-repo-status framework

  cat out/timing_logs/summary.csv >> $perf_file
  pretty $perf_file
}

if $run_soong ; then
  run
fi

if $run_mixed ; then
  run --bazel-mode
fi

pretty $perf_file
