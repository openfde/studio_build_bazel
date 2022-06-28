#!/bin/bash -eu
# Verifies mixed builds when re-triggered without any changes result in quick
# null builds.
# This verification script is designed to be used for continuous integration
# tests, though may also be used for manual developer verification.

if [[ -z ${DIST_DIR+x} ]]; then
  echo "DIST_DIR not set. Using out/dist. This should only be used for manual developer testing."
  DIST_DIR="out/dist"
fi

readonly TARGETS=(
  bluetoothtbd
  com.android.adbd
  com.android.runtime
  droid
  framework-minus-apex
  libbacktrace
  libc
  libfdtrack
  libsimpleperf
)

function build_once {
  local -r loop=$1
  local -r log_file="out/loop-$loop.log"
  mkdir -p out && touch "$log_file"
  echo "Build #$loop ..................................................................."
  NINJA_ARGS='-d explain' build/soong/soong_ui.bash \
    --make-mode \
    --mk-metrics \
    USE_BAZEL_ANALYSIS=1 \
    TARGET_PRODUCT=aosp_arm64 \
    TARGET_BUILD_VARIANT=userdebug \
    "${TARGETS[@]}" \
    dist DIST_DIR=$DIST_DIR  | tee >(grep '^ninja explain:' >"$log_file") | grep -v '^ninja explain:'

  # Verify there are artifacts under the out directory that originated from bazel.
  echo "Verifying OUT_DIR contains bazel-out..."
  if find out/ -type d -name bazel-out &>/dev/null; then
    echo "bazel-out found."
  else
    echo "bazel-out not found. This may indicate that mixed builds are silently not running."
    exit 1
  fi
  local -r explanations=$(wc -l <"$log_file")
  local -r phony=$(grep -c "^ninja explain: edge with output .\+ is a phony output, so is always dirty$" "$log_file")
  if [[ $explanations -eq 0 ]]; then
    echo "Build #$loop had no ninja explanations"
    exit 1
  fi
  if [[ $explanations -eq $phony ]]; then
    echo "Build #$loop was a null build"
  else
    echo "Build #$loop was a non-null build"
    if [[ $loop != 1 ]]; then
      echo "... Expected a null build"
      exit 1
    fi
  fi
}

for ((loop = 1; loop <= 4; loop++)); do
  build_once "$loop"
done
