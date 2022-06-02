"""
Copyright (C) 2022 The Android Open Source Project

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
"""

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load(":api_domain_contribution.bzl", "api_domain_contribution")

# Check that a .json file is created
def _json_output_test_impl(ctx):
  env = analysistest.begin(ctx)
  actions = analysistest.target_actions(env)
  asserts.equals(env, 1, len(actions))
  asserts.equals(env, 1, len(actions[0].outputs.to_list()))
  asserts.equals(env, "json", actions[0].outputs.to_list()[0].extension)
  return analysistest.end(env)

json_output_test = analysistest.make(_json_output_test_impl)

def _json_output_test():
  test_name = "json_output_test"
  subject_name = test_name + "_subject"
  api_domain_contribution(name=subject_name,
              surface_name=subject_name,
              api_domain="system",
              version=1,
              cc_libraries=[],
              tags=["manual"],)
  json_output_test(name=test_name, target_under_test=subject_name)
  return test_name

def api_domain_contribution_test_suite(name):
  native.test_suite(
    name = name,
    tests = [
      _json_output_test(),
    ],
)
