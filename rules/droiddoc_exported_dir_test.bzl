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
    asserts.expect_failure(env, ctx.attr.expected_msg)
    return analysistest.end(env)

droiddoc_exported_dir_test = analysistest.make(
    _test_impl,
    attrs = {
        "expected_dir": attr.string(),
        "expected_srcs": attr.string_list(),
    },
)
droiddoc_exported_dir_failure_test = analysistest.make(
    _failure_test_impl,
    expect_failure = True,
    attrs = {
        "expected_msg": attr.string(),
    },
)

def _tgt(base_name):
    return base_name + "_target"

def _t(base_name):
    return base_name + "_test"

def _test(name, srcs, dir, expected_srcs, expected_dir):
    if dir:
        droiddoc_exported_dir(
            name = _tgt(name),
            dir = dir,
            srcs = srcs,
        )
    else:
        droiddoc_exported_dir(
            name = _tgt(name),
            srcs = srcs,
        )

    droiddoc_exported_dir_test(
        name = _t(name),
        target_under_test = _tgt(name),
        expected_dir = expected_dir,
        expected_srcs = expected_srcs,
    )
    return _t(name)

def _failure_test(name, dir, srcs, expected_msg):
    if dir:
        droiddoc_exported_dir(
            name = _tgt(name),
            dir = dir,
            srcs = srcs,
        )
    else:
        droiddoc_exported_dir(
            name = _tgt(name),
            srcs = srcs,
        )
    droiddoc_exported_dir_failure_test(
        name = _t(name),
        target_under_test = _tgt(name),
        expected_msg = expected_msg,
    )
    return _t(name)

def droiddoc_exported_dir_test_suite(name):
    """Creates test targets for gensrcs.bzl"""
    native.test_suite(
        name = name,
        tests = [
            _test(
                name = "srcs_without_dir",
                dir = None,
                srcs = [":src1.txt", "//build/bazel/rules:src2.txt"],
                expected_dir = "build/bazel/rules",
                expected_srcs = ["src1.txt", "src2.txt"],
            ),
            _test(
                name = "srcs_with_dir",
                dir = "dir",
                srcs = [":dir/src.txt", ":dir/dir2/src.txt"],
                expected_dir = "build/bazel/rules/dir",
                expected_srcs = ["src.txt", "dir2/src.txt"],
            ),
            _failure_test(
                name = "srcs_not_under_dir",
                dir = "some_dir",
                srcs = [":src.txt"],
                expected_msg = "File [build/bazel/rules/src.txt] is not under [build/bazel/rules/some_dir]",
            ),
            _failure_test(
                name = "srcs_not_under_package",
                dir = "some_dir",
                srcs = ["//build/bazel/rules/tradefed:tradefed.sh.tpl"],
                expected_msg = "File [build/bazel/rules/tradefed/tradefed.sh.tpl] is under package [//build/bazel/rules/tradefed] instead of [//build/bazel/rules]",
            ),
            _failure_test(
                name = "srcs_not_under_workspace",
                dir = None,
                srcs = ["@rules_proto//proto:defs.bzl"],
                expected_msg = "File [../rules_proto/proto/defs.bzl] is under a different workspace [rules_proto]",
            ),
        ],
    )
