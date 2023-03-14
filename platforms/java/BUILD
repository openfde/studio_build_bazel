package(
    default_visibility = ["//visibility:public"],
)

load("//build/bazel/rules/java:versions.bzl", "JAVA_VERSIONS")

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
