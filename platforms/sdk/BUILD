package(
    default_visibility = ["//visibility:public"],
)

load("@//prebuilts/sdk:utils.bzl", "utils")

constraint_setting(
    name = "sdk_version",
)

[
    constraint_value(
        name = "%s_%s" % (kind, api_level),
        constraint_setting = ":sdk_version",
    )
    for api_level in utils.API_LEVELS
    for kind in utils.to_kinds(api_level)
]

constraint_value(
    name = "none",
    constraint_setting = ":sdk_version",
)

constraint_value(
    name = "core_platform",
    constraint_setting = ":sdk_version",
)
