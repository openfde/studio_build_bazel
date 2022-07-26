load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load(":sysprop_library.bzl", "SyspropGenInfo", "sysprop_library")

def _provides_src_files_test_impl(ctx):
    env = analysistest.begin(ctx)

    target_under_test = analysistest.target_under_test(env)
    asserts.equals(
        env,
        ["foo.sysprop", "bar.sysprop"],
        [src.label.name for src in target_under_test[SyspropGenInfo].srcs],
    )

    return analysistest.end(env)

provides_src_files_test = analysistest.make(
    _provides_src_files_test_impl,
)

def _test_provides_src_files():
    name = "provides_src_files"
    test_name = name + "_test"
    sysprop_library(
        name = name,
        srcs = ["foo.sysprop", "bar.sysprop"],
        tags = ["manual"],
    )
    provides_src_files_test(
        name = test_name,
        target_under_test = name,
    )
    return test_name

def sysprop_library_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _test_provides_src_files(),
        ],
    )
