load("@bazel_skylib//lib:unittest.bzl", "asserts", "unittest")
load("//build/bazel/rules/common:sdk_version.bzl", "parse_api_level", "sdk_spec_from")

def _parse_api_level_test_impl(ctx):
    env = unittest.begin(ctx)

    _VERSIONS_UNDER_TEST = {
        "current": "current",
        "core_current": "current",
        "core_platform": "current",
        "Tiramisu": "33",
        "33": "33",
        "public_33": "33",
        "none": "current",
    }
    for sdk_version, expected_api_level in _VERSIONS_UNDER_TEST.items():
        asserts.equals(env, expected_api_level, parse_api_level(sdk_version), "unexpected api level parsed for %s" % sdk_version)

    return unittest.end(env)

parse_api_level_test = unittest.make(_parse_api_level_test_impl)

def _sdk_spec_from_test_impl(ctx):
    env = unittest.begin(ctx)

    _VERSIONS_UNDER_TEST = {
        "current": "public_current",
        "core_current": "core_current",
        "core_platform": "core_platform",
        "Tiramisu": "public_33",
        "33": "public_33",
        "public_33": "public_33",
        "none": "none",
        "system_Tiramisu": "system_33",
        "system_32": "system_32",
    }
    for sdk_version, expected_sdk_version in _VERSIONS_UNDER_TEST.items():
        asserts.equals(env, expected_sdk_version, sdk_spec_from(sdk_version), "unexpected sdk version parsed for %s" % sdk_version)

    return unittest.end(env)

sdk_spec_from_test = unittest.make(_sdk_spec_from_test_impl)

def sdk_version_test_suite(name):
    unittest.suite(
        name,
        parse_api_level_test,
        sdk_spec_from_test,
    )
