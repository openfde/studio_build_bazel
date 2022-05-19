load("@bazel_skylib//lib:unittest.bzl", "asserts", "analysistest")
load(":filegroup.bzl", "filegroup")

def _strip_prefix_test(ctx):
    env = analysistest.begin(ctx)

    target_under_test = analysistest.target_under_test(env)
    for file in target_under_test[DefaultInfo].files.to_list():
        asserts.true(env, file.short_path.startswith(target_under_test.label.package + "/"))
        file_path = file.short_path[len(target_under_test.label.package)+1:]
        asserts.false(env, file_path.startswith("filegroup_test_srcs/"), "Filegroup produced file starting with filegroup_test_srcs/, which should've been stripped.")

    return analysistest.end(env)

strip_prefix_test = analysistest.make(_strip_prefix_test)

def _test_strip_prefix():
    filegroup(
        name = "filegroup_with_strip_prefix",
        srcs = ["filegroup_test_srcs/file1.txt", "filegroup_test_srcs/file2.txt"],
        strip_prefix = "filegroup_test_srcs",
        tags = ["manual"],
    )

    strip_prefix_test(
        name = "strip_prefix_test",
        target_under_test = ":filegroup_with_strip_prefix",
    )

def _strip_prefix_failure_test(ctx):
    env = analysistest.begin(ctx)
    asserts.expect_failure(env, "Expected prefix filegroup_test for path filegroup_test_srcs/file1.txt")
    return analysistest.end(env)

strip_prefix_failure_test = analysistest.make(_strip_prefix_failure_test, expect_failure=True)

def _test_strip_prefix_failure():
    filegroup(
        name = "filegroup_with_strip_prefix_failure",
        srcs = ["filegroup_test_srcs/file1.txt", "filegroup_test_srcs/file2.txt"],
        strip_prefix = "filegroup_test", # instead of filegroup_test_srcs
        tags = ["manual"],
    )

    strip_prefix_failure_test(
        name = "strip_prefix_failure_test",
        target_under_test = ":filegroup_with_strip_prefix_failure",
    )

def filegroup_test_suite(name):
    """Creates test targets for filegroup.bzl"""
    _test_strip_prefix()
    _test_strip_prefix_failure()
    native.test_suite(
        name = name,
        tests = [
            ":strip_prefix_test",
            ":strip_prefix_failure_test",
        ],
    )
