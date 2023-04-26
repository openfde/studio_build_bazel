# Soong config variable plus arch/os demonstration

## bazel build

b run //build/bazel/examples/soong_config_variables/plus_arch:build.bazel.examples.soong_config_variables.plus_arch

## Soong build

`m build.bazel.examples.soong_config_variables.plus_arch`

Host location: `out/host/linux-x86/bin/build.bazel.examples.soong_config_variables.plus_arch`

Device location: `$(ANDROID_PRODUCT_OUT)/system/bin/build.bazel.examples.soong_config_variables.plus_arch`
