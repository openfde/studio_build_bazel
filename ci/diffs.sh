#!/bin/bash -eu
# checks the diff between legacy Soong built artifacts and their counterparts
# built with bazel/mixed build

# the following 3 arrays must be of the same size
MODULES=(
  libnativehelper
)
LEGACY_OUTPUTS=(
  out/soong/.intermediates/libnativehelper/libnativehelper/linux_glibc_x86_64_shared/obj/libnativehelper/JNIHelp.o
)
MIXED_OUTPUTS=(
  out/bazel/output/execroot/__main__/bazel-out/linux_x86_64-fastbuild-ST-b4ef1c4402f9/bin/libnativehelper/_objs/libnativehelper_root_c/JNIHelp.o
)

readonly TARGET_PRODUCT=aosp_arm64
readonly TARGET_BUILD_VARIANT=userdebug
readonly AOSP_ROOT="$(readlink -f "$(dirname "$0")"/../../..)"
readonly NINJA_FILE="out/combined-$TARGET_PRODUCT.ninja"
# python is expected in PATH but used only to start a zipped python archive,
# which bundles its own interpreter
readonly stubpython=python3

build/soong/soong_ui.bash \
  --build-mode \
  --all-modules \
  --dir="$(pwd)" \
  bp2build

tools/bazel build --config=bp2build //build/bazel/scripts/difftool:collect_zip
tools/bazel build --config=bp2build //build/bazel/scripts/difftool:difftool_zip
mkdir -p "$AOSP_ROOT/out/diff_metadata/legacy"
mkdir -p "$AOSP_ROOT/out/diff_metadata/mixed"

for ((i = 0; i<${#MODULES[@]}; i++))
do
  MODULE=${MODULES[$i]}
  LEGACY_OUTPUT=${LEGACY_OUTPUTS[$i]}
  MIXED_OUTPUT=${MIXED_OUTPUTS[$i]}
  echo "Building $MODULE for comparison"
  build/soong/soong_ui.bash \
    --make-mode \
    TARGET_PRODUCT=$TARGET_PRODUCT \
    TARGET_BUILD_VARIANT=$TARGET_BUILD_VARIANT \
    "$MODULE"

  $stubpython "$AOSP_ROOT/bazel-bin/build/bazel/scripts/difftool/collect.zip" \
    $NINJA_FILE out/diff_metadata/legacy --file="$LEGACY_OUTPUT"

  build/soong/soong_ui.bash \
    --make-mode \
    USE_BAZEL_ANALYSIS=1 \
    BAZEL_STARTUP_ARGS="--max_idle_secs=5" \
    BAZEL_BUILD_ARGS="--color=no --curses=no --noshow_progress" \
    TARGET_PRODUCT=$TARGET_PRODUCT \
    TARGET_BUILD_VARIANT=$TARGET_BUILD_VARIANT \
    "$MODULE"
  $stubpython "$AOSP_ROOT/bazel-bin/build/bazel/scripts/difftool/collect.zip" \
    $NINJA_FILE out/diff_metadata/mixed --file="$MIXED_OUTPUT"
  $stubpython "$AOSP_ROOT/bazel-bin/build/bazel/scripts/difftool/difftool.zip" \
    --leniency=SEVERE "$AOSP_ROOT/out/diff_metadata/legacy" "$AOSP_ROOT/out/diff_metadata/mixed"
done

