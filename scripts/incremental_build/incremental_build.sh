#!/bin/bash -eux
readonly TOP="$(realpath "$(dirname "$0")/../../../..")"
"$TOP/build/soong/soong_ui.bash" \
  --build-mode \
  --all-modules \
  --dir="$(pwd)" \
  --skip-soong-tests \
  bp2build

ANDROID_BUILD_TOP=$TOP "$TOP/build/bazel/bin/bazel" run --config=bp2build --verbose_failures //build/bazel/scripts/incremental_build -- "$@"

# TODO ... use a zip instead?
#build/bazel/bin/bazel build --config=bp2build //build/bazel/scripts/incremental_build:incremental_build_zip
#readonly ZIP="$(realpath bazel-bin/build/bazel/scripts/incremental_build/incremental_build.zip)"
# python is expected in PATH but used only to start a zipped python archive,
# which bundles its own interpreter. We could also simply use `build/bazel/bin/bazel run`
#readonly stub_python=python3
# stub_python ZIP -- "$@"
