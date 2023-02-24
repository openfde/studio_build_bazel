load("//build/bazel/rules/common:api.bzl", "api")
load("//build/bazel/product_config:utils.bzl", "java_sdk_platform_suffix")
load("//build/bazel/rules/java:versions.bzl", "versions")

def parse_api_level(sdk_version):
    if not sdk_version or sdk_version in ("none", "core_platform"):
        return "current"
    sep_index = sdk_version.rfind("_")
    api_level_string = sdk_version if sep_index < 0 else sdk_version[sep_index + 1:]
    if api_level_string != "current":
        api_level_string = str(api.parse_api_level_from_version(api_level_string))
    return api_level_string

def sdk_spec_from(sdk_version):
    if not sdk_version:
        # TODO(): The closest thing we have to "private" with prebuilts is module_current.
        return "module_current"
    if sdk_version in ("none", "core_platform"):
        return sdk_version
    sep_index = sdk_version.rfind("_")
    kind = "public" if sep_index == -1 else sdk_version[:sep_index]
    return "%s_%s" % (kind, parse_api_level(sdk_version))
