#!/bin/bash -eu

set -o pipefail

# This test contains a number of end to end tests verifying Bazel's integration
# with Soong in Android builds.

TOP="$(readlink -f "$(dirname "$0")"/../../..)"
"$TOP/build/bazel/ci/determinism_test.sh"
"$TOP/build/bazel/ci/mixed_mode_toggle.sh"
