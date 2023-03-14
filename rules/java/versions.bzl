"""Constants and utility functions relating to Java versions and how they map to SDK versions.
"""

load("//prebuilts/sdk:sdk_constants.bzl", "MAX_API_LEVEL")

# All available java versions
JAVA_VERSIONS = [7, 8, 9, 11, 17]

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
