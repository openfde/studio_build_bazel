load("@bazel_skylib//lib:selects.bzl", "selects")
load(":config_setting_boolean_algebra_test.bzl", "config_setting_boolean_algebra_test_suite")

config_setting_boolean_algebra_test_suite(
    name = "config_setting_boolean_algebra_test_suite",
)

# Stamp is a random flag that can only be 1 of 2 values, so it can be used to make
# the always_on/off_config_settings. This is copied from skylib.
config_setting(
    name = "stamp_binary_on_check",
    values = {"stamp": "1"},
    # For some reason bazel requires this to be visible to where
    # always_on_config_setting is used.
    visibility = ["//visibility:public"],
)

config_setting(
    name = "stamp_binary_off_check",
    values = {"stamp": "0"},
    # For some reason bazel requires this to be visible to where
    # always_on_config_setting is used.
    visibility = ["//visibility:public"],
)

selects.config_setting_group(
    name = "always_on_config_setting",
    match_any = [
        ":stamp_binary_off_check",
        ":stamp_binary_on_check",
    ],
    visibility = ["//visibility:public"],
)

selects.config_setting_group(
    name = "always_off_config_setting",
    match_all = [
        ":stamp_binary_off_check",
        ":stamp_binary_on_check",
    ],
    visibility = ["//visibility:public"],
)
