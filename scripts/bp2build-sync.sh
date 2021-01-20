#!/bin/bash
#
# This script rsyncs generated bp2build BUILD files from out/soong/bp2build to
# the top level AOSP source tree.

set -euo pipefail

# Declare packages to be synced here.
declare -a packages=(
  "bionic"
)

# We're in <root>/build/bazel/scripts
AOSP_ROOT="$(dirname $0)/../../.."

for package in ${packages[@]}; do
  echo "Syncing $(dirname $package)"
  rsync -av \
    --include="*/" \
    --include="BUILD.bazel" \
    --exclude="*" \
    "$AOSP_ROOT/out/soong/bp2build/$package" \
    "$AOSP_ROOT/$(dirname $package)"
done
