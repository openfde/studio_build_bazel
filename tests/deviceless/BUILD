# This test suite aggregates all fully converted deviceless tests
# that can run on CI
# b test //build/bazel/tests/deviceless_ci
test_suite(
    name = "deviceless_ci",
    target_compatible_with = ["//build/bazel/platforms/os:linux"],
    tests = [
        '//platform_testing/tests/example/jarhosttest:HelloWorldHostTest',
        '//system/tools/sysprop:sysprop_test',
    ],
)

