load("@bazel_skylib//lib:unittest.bzl", "asserts", "analysistest")
load(":api_levels.bzl", "api_levels", "ApiLevelInfo")

# Tests for Bazel's API level rule/provider implementation.

def _api_levels_test_impl(ctx):
    env = analysistest.begin(ctx)

    target_under_test = analysistest.target_under_test(env)
    asserts.equals(env, ctx.attr.expected_value, target_under_test[ApiLevelInfo].value)
    asserts.equals(env, ctx.attr.expected_number, target_under_test[ApiLevelInfo].number)
    asserts.equals(env, ctx.attr.expected_is_preview, target_under_test[ApiLevelInfo].is_preview)

    return analysistest.end(env)

api_levels_test = analysistest.make(
    _api_levels_test_impl,
    attrs = {
        "expected_value": attr.string(mandatory = True),
        "expected_number": attr.int(mandatory = True),
        "expected_is_preview": attr.bool(mandatory = True),
    })

def _api_levels_tests():
    _LEVELS_UNDER_TEST = {
        "21": ("21", 21, False),
        "30": ("30", 30, False),
        "J-MR1": ("17", 17, False),
        "R" : ("30", 30, False),
        "S" : ("31", 31, False),
        "current" : ("current", 10000, True),
        "Tiramisu" : ("Tiramisu", 0, True),
    }

    tests = []
    for level, expected in _LEVELS_UNDER_TEST.items():
        api_levels.api_level_providing_rule(
            name = level + "_api",
            level = level,
        )

        test_name = "%s_api_levels_test" % level
        api_levels_test(
            name = test_name,
            target_under_test = ":%s_api" % level,
            expected_value = expected[0],
            expected_number = expected[1],
            expected_is_preview = expected[2],
        )
        tests.append(test_name)

    return tests

def api_levels_test_suite(name):
    tests = _api_levels_tests()
    native.test_suite(
        name = name,
        tests = tests,
    )
