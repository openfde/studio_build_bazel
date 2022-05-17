"""
Copyright (C) 2021 The Android Open Source Project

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

def all_test_suites(name, test_suites):
    """Create a root test suite to wrap all provided test suites

    The purpose of this macro is to provide two options for running the tests:
    1. Run all tests by calling the root test suite declared by the macro
    2. Separately run each test suite that is passed into `test_suites` keyword

    For example,
    ```
    gensrcs_tests_suite(name = "gensrcs_tests")

    all_test_suites(
        name = "all_tests",
        test_suites = [":gensrcs_tests"],
    )
    ```

    In local development, run
    ```
    $ b test //build/bazel/rules:all_tests # to run all rule tests
    $ b test //build/bazel/rules:gensrcs_tests # to run tests for gensrcs
    ```

    CI (ci/bp2build.sh) runs `//build/bazel/rules:all_tests` for all tests

    Args:
      name: The name of the test suite
      test_suites: All test suites that need to be run under the wrapper test
      suite
    """
    native.test_suite(name = name, tests = test_suites)
