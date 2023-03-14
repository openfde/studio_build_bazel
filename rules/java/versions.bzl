"""Constants and utility functions relating to Java versions and how they map to SDK versions.
"""

# All available java versions
_JAVA_VERSIONS = [7, 8, 9, 11, 17]

def _to_java_versions(api_level_string):
    """Returns all possible java versions that can be used at the given api level."""
    if api_level_string == "current":
        return [7, 8, 9, 11, 17]
    api_level = int(api_level_string)
    if api_level <= 23:
        return [7]
    if api_level <= 29:
        return [7, 8]
    if api_level <= 31:
        return [7, 8, 9]
    if api_level <= 33:
        return [7, 8, 9, 11]
    return [7, 8, 9, 11, 17]

versions = struct(
    JAVA_VERSIONS = _JAVA_VERSIONS,
    to_java_versions = _to_java_versions,
)
