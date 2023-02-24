package(
    default_visibility = ["//visibility:public"],
)

load("//prebuilts/sdk:sdk_constants.bzl", "API_LEVELS", "JAVA_VERSIONS", "to_kinds")

constraint_setting(
    name = "sdk_version",
)

[
    constraint_value(
        name = "%s_%s" % (kind, api_level),
        constraint_setting = ":sdk_version",
    )
    for api_level in API_LEVELS
    for kind in to_kinds(api_level)
]

constraint_value(
    name = "none",
    constraint_setting = ":sdk_version",
)

constraint_value(
    name = "core_platform",
    constraint_setting = ":sdk_version",
)

constraint_setting(
    name = "java_version",
)

[
    constraint_value(
        name = "%s" % java_version,
        constraint_setting = "java_version",
    )
    for java_version in JAVA_VERSIONS
]
