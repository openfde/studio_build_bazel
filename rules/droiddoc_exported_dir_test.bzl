# Copyright (C) 2022 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load(":droiddoc_exported_dir.bzl", "DroiddocExportedDirInfo", "droiddoc_exported_dir")

def _test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)
    info = target[DroiddocExportedDirInfo]
    asserts.equals(env, expected = [], actual = analysistest.target_actions(env), msg = "no actions expected")
    asserts.equals(env, expected = ctx.attr.expected_dir, actual = info.dir)
    asserts.equals(env, expected = ctx.attr.expected_srcs, actual = info.srcs)

    return analysistest.end(env)

def _failure_test_impl(ctx):
    env = analysistest.begin(ctx)
    asserts.expect_failure(env, "Each src must be relative to build/bazel/rules/yikes but build/bazel/rules/hiya.txt is not")
    return analysistest.end(env)

droiddoc_exported_dir_test = analysistest.make(_test_impl, attrs = {
    "expected_dir": attr.string(),
    "expected_srcs": attr.string_list(),
})
droiddoc_exported_dir_failure_test = analysistest.make(_failure_test_impl, expect_failure = True)

def _target(test_name):
    return test_name + "_target"

def _test(name, srcs, dir, expected_srcs, expected_dir):
    if dir:
        droiddoc_exported_dir(
            name = _target(name),
            dir = dir,
            srcs = srcs,
        )
    else:
        droiddoc_exported_dir(
            name = _target(name),
            srcs = srcs,
        )

    droiddoc_exported_dir_test(
        name = name,
        target_under_test = _target(name),
        expected_dir = expected_dir,
        expected_srcs = expected_srcs,
    )
    return name

def _failure_test():
    name = "src_not_under_dir_test"
    droiddoc_exported_dir(
        name = _target(name),
        dir = "yikes",
        srcs = [":hiya.txt"],
    )
    droiddoc_exported_dir_failure_test(
        name = name,
        target_under_test = _target(name),
    )
    return name

def droiddoc_exported_dir_test_suite(name):
    """Creates test targets for gensrcs.bzl"""
    native.test_suite(
        name = name,
        tests = [
            _test(
                name = "srcs_without_dir_test",
                dir = None,
                srcs = [":src.txt"],
                expected_dir = "build/bazel/rules",
                expected_srcs = ["src.txt"],
            ),
            _test(
                name = "srcs_with_dir_test",
                dir = "dir",
                srcs = [":dir/src.txt", ":dir/dir2/src.txt"],
                expected_dir = "build/bazel/rules/dir",
                expected_srcs = ["src.txt", "dir2/src.txt"],
            ),
            _failure_test(),
        ],
    )
