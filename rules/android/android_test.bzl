load("//build/bazel/rules/android:android_binary.bzl", "android_binary")
load("//build/bazel/rules/tradefed:tradefed.bzl", "LANGUAGE_ANDROID", "TEST_DEP_SUFFIX", "tradefed_test_suite")

def android_test(
        name,
        tags = [],
        visibility = ["//visibility:private"],
        **kwargs):
    test_dep_name = name + TEST_DEP_SUFFIX
    android_binary(
        name = test_dep_name,
        tags = tags,
        visibility = ["//visibility:private"],
        **kwargs
    )

    tradefed_test_suite(
        name = name,
        test_dep = test_dep_name,
        test_config = None,
        template_test_config = None,
        template_configs = None,
        template_install_base = None,
        device_driven_test_config = "//build/make/core:instrumentation_test_config_template.xml",
        runs_on = ["device"],
        tags = tags,
        visibility = visibility,
        test_language = LANGUAGE_ANDROID,
    )
