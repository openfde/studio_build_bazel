# This .bzl file is a transcription of build/soong/android/api_levels.go.

load("@bazel_skylib//lib:dicts.bzl", "dicts")
load("@soong_injection//product_config:product_variables.bzl", _product_vars = "product_vars")

# An API level, which may be a finalized (numbered) API, a preview (codenamed)
# API, or the future API level (10000). Can be parsed from a string with
# ApiLevelFromUser or ApiLevelOrPanic.
#
# The different *types* of API levels are handled separately. Currently only
# Java has these, and they're managed with the SdkKind enum of the SdkSpec. A
# future cleanup should be to migrate SdkSpec to using ApiLevel instead of its
# SdkVersion int, and to move SdkSpec into this package.
ApiLevelInfo = provider(
    fields = {
        "value": "The string representation of the API level.",
        # A number associated with the API level. The exact value depends on
        # whether this API level is a preview or final API.
        #
        # For final API levels, this is the assigned version number.
        #
        # For preview API levels, this value has no meaning except to index known
        # previews to determine ordering.
        "number": "A number associated with the API level.",
        "is_preview": "Identifies this API level as either a preview or final API level.",
    },
)

_API_LEVELS_MAP = {
    "G":     9,
    "I":     14,
    "J":     16,
    "J-MR1": 17,
    "J-MR2": 18,
    "K":     19,
    "L":     21,
    "L-MR1": 22,
    "M":     23,
    "N":     24,
    "N-MR1": 25,
    "O":     26,
    "O-MR1": 27,
    "P":     28,
    "Q":     29,
    "R":     30,
    "S":     31,
}

# Base constant for preview API levels.
PREVIEW_API_LEVEL_BASE = 9000

# Placeholder constant for unreleased API levels.
FUTURE_API_LEVEL_INT = 10000

FUTURE_API_LEVEL_INFO = ApiLevelInfo(
    value = "current",
    number = FUTURE_API_LEVEL_INT,
    is_preview = True,
)

def _api_levels_map():
    ret = dicts.add(_API_LEVELS_MAP, {})

    offset = 0
    for codename in _product_vars["Platform_version_active_codenames"]:
        ret = dicts.add(ret, {
            codename: PREVIEW_API_LEVEL_BASE + offset,
        })
        offset += 1

    return ret

def _final_codenames_map():
    ret = dicts.add(_API_LEVELS_MAP, {})

    # TODO: Differentiate "current" and "future".
    # The code base calls it FutureApiLevel, but the spelling is "current",
    # and these are really two different things. When defining APIs it
    # means the API has not yet been added to a specific release. When
    # choosing an API level to build for it means that the future API level
    # should be used, except in the case where the build is finalized in
    # which case the platform version should be used. This is *weird*,
    # because in the circumstance where API foo was added in R and bar was
    # added in S, both of these are usable when building for "current" when
    # neither R nor S are final, but the S APIs stop being available in a
    # final R build.
    if _product_vars["Platform_sdk_final"]:
        ret = dicts.add(ret, {
            "current": _final_or_future_int(_product_vars["Platform_sdk_version"])
        })

    return ret

def _preview_api_levels():
    levels = []
    offset = 0
    for codename in _product_vars["Platform_version_active_codenames"]:
        levels.append(ApiLevelInfo(
            value = codename,
            number = offset,
            is_preview = True,
        ))
        offset += 1
    return levels

def _final_or_future_int(api_level_info):
    if api_level_info.is_preview:
        return FUTURE_API_LEVEL_INT
    else:
        return api_level_info.number

# final_or_preview_int distinguishes preview versions from "current" (future).
# This is for "native" stubs and should be in sync with ndkstubgen/getApiLevelsMap().
# - "current" -> future (10000)
# - preview codenames -> preview base (9000) + index
# - otherwise -> cast to int
def _final_or_preview_int(api_level_info):
    if _is_current(api_level_info):
        return api_level_info.number
    if _is_preview(api_level_info):
        return PREVIEW_API_LEVEL_BASE + api_level_info.number
    else:
        return api_level_info.number

def _is_current(api_level_info):
    return api_level_info == "current"

def _is_preview(api_level_info):
    return api_level_info.is_preview

def _api_level_info_from_string(level):
    if level == "current":
        return FUTURE_API_LEVEL_INFO

    for preview_level in _preview_api_levels():
        if level == preview_level.value:
            return preview_level

    # If the level is the codename of an API level has been finalized, this
    # function returns the API level number associated with that API level. If the
    # input is *not* a finalized codename, the input is returned unmodified.
    #
    # For example, at the time of writing, S has been finalized as API level 31,
    # but T is in development so it has no number assigned. For the following
    # inputs:
    #
    # * "30" -> "30"
    # * "R" -> "30"
    # * "S" -> "31"
    # * "T" -> "T"
    canonical_level = _final_codenames_map().get(level)
    if canonical_level == None:
        if not level.isdigit():
            fail("%s could not be parsed as an integer and is not a recognized codename." % level)
        canonical_level = int(level)
    api_level_info = ApiLevelInfo(
        value = str(canonical_level),
        number = canonical_level,
        is_preview = False,
    )

    return api_level_info

def _api_level_providing_rule_impl(ctx):
    level = ctx.attr.level
    api_level_info = _api_level_info_from_string(level)
    return [api_level_info]

_api_level_providing_rule = rule(
    implementation = _api_level_providing_rule_impl,
    attrs = {
        "level": attr.string(mandatory = True),
    }
)

api_levels = struct(
    is_current = _is_current,
    is_preview = _is_preview,
    final_or_future_int = _final_or_future_int,
    final_or_preview_int = _final_or_preview_int,
    final_codenames_map = _final_codenames_map,
    api_levels_map = _api_levels_map,
    api_level_providing_rule = _api_level_providing_rule,
)
