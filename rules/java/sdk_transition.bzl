load("//prebuilts/sdk:sdk_constants.bzl", "API_LEVELS")
load("@soong_injection//product_config_platforms:current_product.bzl", "current_product")

NORMALIZED_JAVA_VERSION_TO_JAVA_VERSION = {
    "": 11,
    "1.7": 7,
    "1.8": 8,
    "1.9": 9,
    "11": 11,
    "17": 17,
}

def _sdk_transition_impl(settings, attr):
    java_version = NORMALIZED_JAVA_VERSION_TO_JAVA_VERSION[attr.java_version]
    sdk_version = attr.sdk_version
    if not sdk_version:
        sdk_version = "public_current"
    elif sdk_version in API_LEVELS:
        sdk_version = "public_%s" % attr.sdk_version
    elif "_" not in sdk_version and sdk_version != "none":
        sdk_version = "%s_current" % attr.sdk_version
    exec_platform = settings["//command_line_option:host_platform"]
    if all([exec_platform == platform for platform in settings["//command_line_option:platforms"]]):
        return {"//command_line_option:platforms": settings["//command_line_option:platforms"]}
    return {"//command_line_option:platforms": "@soong_injection//product_config_platforms/products/%s:%s__internal_java_%s_android_%s" % (current_product, current_product, java_version, sdk_version)}

sdk_transition = transition(
    implementation = _sdk_transition_impl,
    inputs = ["//command_line_option:host_platform", "//command_line_option:platforms"],
    outputs = ["//command_line_option:platforms"],
)
