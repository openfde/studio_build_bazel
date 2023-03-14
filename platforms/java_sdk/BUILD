load(":utils.bzl", "java_sdk_platform")
load("//prebuilts/sdk:utils.bzl", prebuilt_sdk_utils = "utils")
load("//build/bazel/rules/java:versions.bzl", "versions")

[
    platform(
        name = java_sdk_platform(java_version, "none"),
        constraint_values = [
            "//build/bazel/platforms/java:%s" % java_version,
            "//build/bazel/platforms/sdk:none",
        ],
        visibility = ["//prebuilts/sdk:__subpackages__"],
    )
    for java_version in versions.JAVA_VERSIONS
]

[
    platform(
        name = java_sdk_platform(
            java_version,
            "%s_%s" % (kind, api_level),
        ),
        constraint_values = [
            "@//build/bazel/platforms/java:%s" % java_version,
            "@//build/bazel/platforms/sdk:%s" % api_level,
            "@//build/bazel/platforms/sdk:%s" % kind,
        ],
        visibility = ["@//prebuilts/sdk:__subpackages__"],
    )
    for api_level in prebuilt_sdk_utils.API_LEVELS
    for java_version in versions.to_java_versions(api_level)
    for kind in prebuilt_sdk_utils.available_sdk_kinds_for_api_level(api_level)
]
