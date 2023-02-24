load("@soong_injection//product_config_platforms:current_product.bzl", "current_product")
load("//build/bazel/rules/java:versions.bzl", "get_java_version")
load("//build/bazel/rules/common:sdk_version.bzl", "sdk_spec_from")

def _sdk_transition_impl(settings, attr):
    sdk_version, api_level_string = sdk_spec_from(attr.sdk_version)
    java_version = get_java_version(attr.java_version, api_level_string)

    exec_platform = settings["//command_line_option:host_platform"]
    if all([exec_platform == platform for platform in settings["//command_line_option:platforms"]]):
        return {"//command_line_option:platforms": settings["//command_line_option:platforms"]}

    return {"//command_line_option:platforms": "@soong_injection//product_config_platforms/products/%s:%s__internal_java_%s_android_%s" % (current_product, current_product, java_version, sdk_version)}

sdk_transition = transition(
    implementation = _sdk_transition_impl,
    inputs = ["//command_line_option:host_platform", "//command_line_option:platforms"],
    outputs = ["//command_line_option:platforms"],
)
