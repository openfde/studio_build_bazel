#!/bin/bash -eux
# This is a manual test that can be run to verify that the soong config variables + os combinations
# are working correctly. Requires a connected android device that can accept binaries built for
# the current lunch target.

if [[ -z "$TARGET_PRODUCT" ]]; then
    echo "Please run lunch first"
    exit 1
fi

adb root

# Host build and diff
$ANDROID_BUILD_TOP/build/soong/soong_ui.bash --make-mode build.bazel.examples.soong_config_variables.plus_arch
b build //build/bazel/examples/soong_config_variables/plus_arch:build.bazel.examples.soong_config_variables.plus_arch
diff <($ANDROID_BUILD_TOP/out/host/linux-x86/bin/build.bazel.examples.soong_config_variables.plus_arch) <($ANDROID_BUILD_TOP/bazel-bin/build/bazel/examples/soong_config_variables/plus_arch/build.bazel.examples.soong_config_variables.plus_arch)

# Device build and diff. The soong build from before will have built both host and device variants,
# so we don't need to build that again.
b build --config=android //build/bazel/examples/soong_config_variables/plus_arch:build.bazel.examples.soong_config_variables.plus_arch
adb push $ANDROID_PRODUCT_OUT/system/bin/build.bazel.examples.soong_config_variables.plus_arch /data/test_soong
adb push $ANDROID_BUILD_TOP/bazel-bin/build/bazel/examples/soong_config_variables/plus_arch/build.bazel.examples.soong_config_variables.plus_arch /data/test_bazel
diff <(adb shell /data/test_soong) <(adb shell /data/test_bazel)

echo Success
