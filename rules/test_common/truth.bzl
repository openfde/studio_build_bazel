# Copyright (C) 2023 The Android Open Source Project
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

"""
Utilities for using rules_testing truth framework
"""

load("@rules_testing//lib/private:expect.bzl", "Expect")
load("@rules_testing//lib/private:expect_meta.bzl", "ExpectMeta")

def expect_with_failure_expr(env, expr):
    """
    Helper to change the expr value of the rules_testing Expect object

    Using the typical env.expect pattern for getting an Expect object in the
    rules_testing API does not allow for the customization of error
    messages. This helper function provides one means of doing so by allowing
    the caller to provide a custom expression, which is mainly intended to
    represent the "call stack" of the object under test. Here's an example of
    what this might look like if used on an assertion for a collection:

    In test <test impl name>: in test <test label>
    value of: <expr> # This is what this helper allows the caller to modify
    x missing:
      <missing values>
    y unexpected:
      <unexpected values>
    expected exactly:
      <full expected collection>
    actual values:
      <full actual collection>

    Note that, in some cases (including the case of collections), additional
    "expr" values can be appended automatically by the API, which may look a
    little odd. For example,
    expect_with_failure_expr(env, "foo").that_collection(...) will produce the
    final expr "foo.collection" instead of just "foo". There may be ways to
    circumvent this, such as using the expr parameter of the subject creation
    function: that_collection(..., expr = ""). Note that this parameter may not
    be available in all cases.
    """
    return Expect.new(
        env,
        ExpectMeta.new(env, exprs = [expr]),
    )
