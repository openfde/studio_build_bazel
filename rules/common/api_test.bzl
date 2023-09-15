load("@bazel_skylib//lib:unittest.bzl", "asserts", "unittest")
load("//build/bazel/rules/common:api.bzl", "api", "api_from_product")

def _api_levels_test_impl(ctx):
    env = unittest.begin(ctx)

    # schema: version string to parse: expected api int
    _LEVELS_UNDER_TEST = {
        # numbers
        "9": 9,  # earliest released number
        "21": 21,
        "30": 30,
        "33": 33,
        # unchecked non final api level (not finalized, not preview, not current)
        "1234": 1234,
        "8999": 8999,
        "9999": 9999,
        "10001": 10001,
        # letters
        "G": 9,  # earliest released letter
        "J-MR1": 17,
        "R": 30,
        "S": 31,
        "S-V2": 32,
        # codenames
        "Tiramisu": 33,
        "UpsideDownCake": 9000,
        "current": 10000,
        "9000": 9000,
        "10000": 10000,
    }

    for level, expected in _LEVELS_UNDER_TEST.items():
        asserts.equals(env, expected, api.parse_api_level_from_version(level), "unexpected api level parsed for %s" % level)

    return unittest.end(env)

api_levels_test = unittest.make(_api_levels_test_impl)

def _final_or_future_test_impl(ctx):
    env = unittest.begin(ctx)

    # schema: version string to parse: expected api int
    _LEVELS_UNDER_TEST = {
        # finalized
        "30": 30,
        "33": 33,
        "S": 31,
        "S-V2": 32,
        "Tiramisu": 33,
        # not finalized
        "UpsideDownCake": 10000,
        "current": 10000,
        "9000": 10000,
        "10000": 10000,
    }

    for level, expected in _LEVELS_UNDER_TEST.items():
        asserts.equals(
            env,
            expected,
            api.final_or_future(api.parse_api_level_from_version(level)),
            "unexpected final or future api for %s" % level,
        )

    return unittest.end(env)

final_or_future_test = unittest.make(_final_or_future_test_impl)

def _compare_test_impl(ctx):
    env = unittest.begin(ctx)
    platform_sdk_variables = struct(
        platform_sdk_final = False,
        platform_sdk_version = 33,
        platform_sdk_codename = "UpsideDownCake",
        platform_version_active_codenames = ["ChocolateCake", "Danish"],
    )
    _LEVELS_UNDER_TEST = {
        ("current", "30"): 1,
        ("30", "current"): -1,
        ("current", "ChocolateCake"): 1,
        ("Danish", "current"): -1,
        ("ChocolateCake", "Danish"): -1,
        ("current", "current"): 0,
        ("30", "29"): 1,
        ("29", "30"): -1,
        ("30", "30"): 0,
    }
    for (level_a, level_b), expected_compare_result in _LEVELS_UNDER_TEST.items():
        asserts.equals(
            env,
            expected_compare_result,
            api_from_product(platform_sdk_variables).compare(level_a, level_b),
            "unexpected compare results between levels %s and %s" % (level_a, level_b),
        )
    return unittest.end(env)

compare_test = unittest.make(_compare_test_impl)

def api_levels_test_suite(name):
    unittest.suite(
        name,
        api_levels_test,
        final_or_future_test,
        compare_test,
    )
