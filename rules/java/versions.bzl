"""Constants and utility functions relating to Java versions and how they map to SDK versions.
"""

load("//prebuilts/sdk:sdk_constants.bzl", "MAX_API_LEVEL")

# The default java version used absent any java_version or sdk_version specification.
DEFAULT_JAVA_VERSION = 11

# All available java versions
JAVA_VERSIONS = [7, 8, 9, 11, 17]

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

def get_java_version(java_version, api_level_string = None):
    """Returns the java version to use for a given target based on the java_version set by this target and the api_level_string extracted from sdk_version."""
    if java_version:
        return NORMALIZED_JAVA_VERSIONS[java_version]
    elif api_level_string:
        return default_java_version(api_level_string)
    return DEFAULT_JAVA_VERSION

def to_java_versions(api_level_string):
    """Returns all possible java versions that can be used at the given api level."""

    # TODO: add 17 when it is supported.
    if api_level_string == "current":
        return [7, 8, 9, 11]
    api_level = int(api_level_string)
    if api_level <= 23:
        return [7]
    if api_level <= 29:
        return [7, 8]
    if api_level <= 31:
        return [7, 8, 9]

    # TODO: add 17 for 32 and above.
    if api_level < MAX_API_LEVEL:
        return [7, 8, 9, 11]

def default_java_version(api_level_string):
    """Returns the default java version for the input api level."""
    return max(to_java_versions(api_level_string))
