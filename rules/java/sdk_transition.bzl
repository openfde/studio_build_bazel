load("//build/bazel/rules/java:versions.bzl", "versions")
load("//build/bazel/product_config:utils.bzl", "java_sdk_platform_suffix")
load("//build/bazel/rules/common:sdk_version.bzl", "parse_api_level", "sdk_spec_from")

def _sdk_transition_impl(settings, attr):
    exec_platform = settings["//command_line_option:host_platform"]
    if all([exec_platform == platform for platform in settings["//command_line_option:platforms"]]):
        return {"//command_line_option:platforms": settings["//command_line_option:platforms"]}

    api_level = parse_api_level(attr.sdk_version)
    java_version = versions.get_java_version(attr.java_version, api_level)
    sdk_version = sdk_spec_from(attr.sdk_version)
    platform_suffix = java_sdk_platform_suffix(java_version, sdk_version)
    return {
        "//command_line_option:platforms": [
            str(platform).partition("__internal")[0] + platform_suffix
            for platform in settings["//command_line_option:platforms"]
        ],
    }

sdk_transition = transition(
    implementation = _sdk_transition_impl,
    inputs = ["//command_line_option:host_platform", "//command_line_option:platforms"],
    outputs = ["//command_line_option:platforms"],
)
