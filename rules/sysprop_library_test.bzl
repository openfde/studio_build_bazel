load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load(":sysprop_library.bzl", "SyspropGenInfo", "sysprop_library")

def _returns_src_files_in_provider_test_impl(ctx):
    env = analysistest.begin(ctx)

    target_under_test = analysistest.target_under_test(env)
    asserts.equals(
        env,
        ["foo.sysprop", "bar.sysprop"],
        [src.label.name for src in target_under_test[SyspropGenInfo].srcs],
    )

    return analysistest.end(env)

returns_src_files_in_provider_test = analysistest.make(
    _returns_src_files_in_provider_test_impl,
)

def _test_returns_src_files_in_provider():
    name = "returns_src_files_in_provider"
    test_name = name + "_test"
    sysprop_library(
        name = name,
        srcs = ["foo.sysprop", "bar.sysprop"],
        tags = ["manual"],
    )
    returns_src_files_in_provider_test(
        name = test_name,
        target_under_test = name,
    )
    return test_name

def sysprop_library_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _test_returns_src_files_in_provider(),
        ],
    )
