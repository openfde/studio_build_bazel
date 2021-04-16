#!/bin/bash -eu

if [[ -z ${DIST_DIR+x} ]]; then
  echo "DIST_DIR not set. Using out/dist. This should only be used for manual developer testing."
  DIST_DIR="out/dist"
fi

function runcommand() {
  echo "$@"
  "$@"
}

# Generate BUILD files into out/soong/bp2build
runcommand build/bazel/scripts/milestone-2/demo.sh generate

# Remove the ninja_build output marker file to communicate to buildbot that this is not a regular Ninja build, and its
# output should not be parsed as such.
runcommand rm -f out/ninja_build

# Copy bp2build files into local directory.
runcommand build/bazel/scripts/milestone-2/demo.sh sync

# Build targets under bionic/ for various architectures
runcommand tools/bazel --max_idle_secs=5 build --color=no --curses=no --show_progress_rate_limit=5 --platforms //build/bazel/platforms:android_x86 //bionic/...
runcommand tools/bazel --max_idle_secs=5 build --color=no --curses=no --show_progress_rate_limit=5 --platforms //build/bazel/platforms:android_x86_64 //bionic/...
runcommand tools/bazel --max_idle_secs=5 build --color=no --curses=no --show_progress_rate_limit=5 --platforms //build/bazel/platforms:android_arm //bionic/...
runcommand tools/bazel --max_idle_secs=5 build --color=no --curses=no --show_progress_rate_limit=5 --platforms //build/bazel/platforms:android_arm64 //bionic/...

# Run tests.
runcommand tools/bazel --max_idle_secs=5 test --color=no --curses=no --show_progress_rate_limit=5 --test_output=errors //build/bazel/tests/...

# Restore the BUILD.bazel files that got backed up in the sync step.
runcommand build/bazel/scripts/milestone-2/demo.sh cleanup
