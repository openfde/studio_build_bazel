load("//build/bazel/rules/common:api.bzl", "api")

def sdk_spec_from(sdk_version):
    if not sdk_version:
        # TODO(): The closest thing we have to "private" with prebuilts is module_current.
        return "module_current", "current"
    if sdk_version in ("none", "core_platform"):
        return sdk_version, "current"

    sep_index = sdk_version.rfind("_")
    api_level_string = sdk_version if sep_index < 0 else sdk_version[sep_index + 1:]
    if api_level_string != "current":
        api_level_string = str(api.parse_api_level_from_version(api_level_string))
    kind = "public" if sep_index == -1 else sdk_version[:sep_index]
    return "%s_%s" % (kind, api_level_string), api_level_string
