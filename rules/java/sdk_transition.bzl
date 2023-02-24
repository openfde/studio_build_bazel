load("//prebuilts/sdk:sdk_constants.bzl", "API_LEVELS", "default_java_version")
load("@soong_injection//product_config_platforms:current_product.bzl", "current_product")
load("//build/bazel/rules/common:api.bzl", "parse_api_level_from_version")

DEFAULT_JAVA_VERSION = 11

NORMALIZED_JAVA_VERSIONS = {
    "1.7": 7,
    "7": 7,
    "1.8": 8,
    "8": 8,
    "1.9": 9,
    "9": 9,
    "11": 11,
    "17": 17,
}

def normalize_java_version(java_version, api_level_string = None):
    if java_version:
        return NORMALIZED_JAVA_VERSIONS[java_version]
    elif api_level_string:
        return default_java_version(api_level_string)
    return DEFAULT_JAVA_VERSION

def sdk_spec_from(sdk_version):
    if not sdk_version or sdk_version == "private":
        # TODO(): The closest thing we have to "private" with prebuilts is module_current.
        return "module_current", "current"
    elif sdk_version in ("none", "core_platform"):
        return sdk_version, "current"
    else:
        sep_index = sdk_version.rfind("_")
        api_level_string = sdk_version if sep_index < 0 else sdk_version[sep_index + 1:]
        if api_level_string != "current":
            api_level_string = str(parse_api_level_from_version(api_level_string))
        kind = "public" if sep_index == -1 else sdk_version[:sep_index]
        return "%s_%s" % (kind, api_level_string), api_level_string

def _sdk_transition_impl(settings, attr):
    sdk_version, api_level_string = sdk_spec_from(attr.sdk_version)
    java_version = normalize_java_version(attr.java_version, api_level_string)

    exec_platform = settings["//command_line_option:host_platform"]
    if all([exec_platform == platform for platform in settings["//command_line_option:platforms"]]):
        return {"//command_line_option:platforms": settings["//command_line_option:platforms"]}

    return {"//command_line_option:platforms": "@soong_injection//product_config_platforms/products/%s:%s__internal_java_%s_android_%s" % (current_product, current_product, java_version, sdk_version)}

sdk_transition = transition(
    implementation = _sdk_transition_impl,
    inputs = ["//command_line_option:host_platform", "//command_line_option:platforms"],
    outputs = ["//command_line_option:platforms"],
)
