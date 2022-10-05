# Copyright (C) 2022 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

load(":apex_key.bzl", "ApexKeyInfo", "apex_key")
load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

def _apex_key_test(ctx):
    env = analysistest.begin(ctx)
    target_under_test = analysistest.target_under_test(env)
    asserts.equals(
        env,
        ctx.attr.expected_private_key_short_path,
        target_under_test[ApexKeyInfo].private_key.short_path,
    )
    asserts.equals(
        env,
        ctx.attr.expected_public_key_short_path,
        target_under_test[ApexKeyInfo].public_key.short_path,
    )
    return analysistest.end(env)

apex_key_test = analysistest.make(
    _apex_key_test,
    attrs = {
        "expected_private_key_short_path": attr.string(mandatory = True),
        "expected_public_key_short_path": attr.string(mandatory = True),
    },
)

def _test_apex_key_file_targets_with_key_name_attribute():
    name = "apex_key_file_targets_with_key_name_attribute"
    test_name = name + "_test"
    apex_name = name + "_apex"

    apex_key(
        name = name,
        private_key_name = "priv",
        public_key_name = "pub",
    )

    apex_key_test(
        name = test_name,
        target_under_test = name,
        expected_private_key_short_path = native.package_name() + "/priv",
        expected_public_key_short_path = native.package_name() + "/pub",
    )

    return test_name

def _test_apex_key_file_targets_with_key_attribute():
    name = "apex_key_file_targets_with_key_attribute"
    test_name = name + "_test"
    apex_name = name + "_apex"

    apex_key(
        name = name,
        # Referring to file targets with plain strings work as well, as bazel
        # will parse these labels as file targets in the same package.
        private_key = "priv",
        public_key = "pub",
    )

    apex_key_test(
        name = test_name,
        target_under_test = name,
        expected_private_key_short_path = native.package_name() + "/priv",
        expected_public_key_short_path = native.package_name() + "/pub",
    )

    return test_name

def _test_apex_key_generated_keys():
    name = "apex_key_generated_keys"
    test_name = name + "_test"
    apex_name = name + "_apex"

    native.genrule(
        name = "priv_generated",
        outs = ["gen/priv.generated"],
        cmd = "noop",
        tags = ["manual"],
    )

    native.genrule(
        name = "pub_generated",
        outs = ["gen/pub.generated"],
        cmd = "noop",
        tags = ["manual"],
    )

    apex_key(
        name = name,
        private_key = "priv_generated",
        public_key = "pub_generated",
    )

    apex_key_test(
        name = test_name,
        target_under_test = name,
        expected_private_key_short_path = native.package_name() + "/gen/priv.generated",
        expected_public_key_short_path = native.package_name() + "/gen/pub.generated",
    )

    return test_name

def apex_key_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _test_apex_key_file_targets_with_key_name_attribute(),
            _test_apex_key_file_targets_with_key_attribute(),
            _test_apex_key_generated_keys(),
        ],
    )
