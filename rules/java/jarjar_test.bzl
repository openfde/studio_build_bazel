"""
Copyright (C) 2023 The Android Open Source Project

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
load("@bazel_skylib//lib:sets.bzl", "sets")
load(":library.bzl", "java_library")
load("//build/bazel/rules/test_common:rules.bzl", "expect_failure_test")

def _jarjar_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)

    asserts.set_equals(
        env,
        expected = sets.make(ctx.attr.expected_runtime_jars),
        actual = sets.make([
            jar.short_path
            for jar in target[JavaInfo].transitive_runtime_jars.to_list()
        ]),
        msg = "incorrect transitive runtime jars",
    )

    asserts.set_equals(
        env,
        expected = sets.make(ctx.attr.expected_compile_jars),
        actual = sets.make([
            jar.short_path
            for jar in target[JavaInfo].compile_jars.to_list()
        ]),
        msg = "incorrect compile_jars",
    )

    return analysistest.end(env)

jarjar_test = analysistest.make(
    _jarjar_test_impl,
    attrs = {
        "expected_runtime_jars": attr.string_list(
            mandatory = True,
        ),
        "expected_compile_jars": attr.string_list(
            mandatory = True,
        ),
    },
)

def _test_jarjar(
        *,
        exports_dep = False,
        dep_neverlink = False,
        dep_exports_transitive_dep = False,
        transitive_dep_neverlink = False,
        expected_runtime_jars = [],
        expected_compile_jars = [],
        expected_error = None):
    name = "jarjar"
    if exports_dep:
        name += "-exports-dep"
    if dep_neverlink:
        name += "-dep_neverlink"
    if dep_exports_transitive_dep:
        name += "-dep_exports_transitive_dep"
    if transitive_dep_neverlink:
        name += "-transitive_dep_neverlink"

    transitive_dep_name = name + "_transitive_dep"
    dep_name = name + "_dep"
    target_name = name + "_target"
    test_name = name + "_test"

    java_library(
        name = transitive_dep_name,
        neverlink = transitive_dep_neverlink,
        sdk_version = "current",
        srcs = ["A.java"],
        tags = ["manual"],
    )
    java_library(
        name = dep_name,
        deps = [transitive_dep_name],
        exports = (
            [transitive_dep_name] if dep_exports_transitive_dep else []
        ),
        neverlink = dep_neverlink,
        sdk_version = "current",
        srcs = ["A.java"],
        tags = ["manual"],
    )
    java_library(
        name = target_name,
        deps = [dep_name],
        exports = [dep_name] if exports_dep else [],
        jarjar_rules = "jarjar_rules.txt",
        sdk_version = "current",
        srcs = ["A.java"],
        tags = ["manual"],
    )

    if expected_error:
        expect_failure_test(
            name = test_name,
            target_under_test = target_name,
            failure_message = expected_error,
        )
    else:
        jarjar_test(
            name = test_name,
            target_under_test = target_name,
            expected_runtime_jars = [
                "%s/%s/%s/lib%s_%s" % (
                                native.package_name(),
                                target_name,
                                native.package_name(),
                                name,
                                jar_name
                )
                for jar_name in expected_runtime_jars
            ],
            expected_compile_jars = [
                "%s/%s/%s/lib%s_%s" % (
                                native.package_name(),
                                target_name,
                                native.package_name(),
                                name,
                                jar_name
                )
                for jar_name in expected_compile_jars
            ],
        )

    return test_name

def _create_jarjar_tests():
    return [
        _test_jarjar(**testcase)
        for testcase in [
            {
                "exports_dep": False,
                "dep_neverlink": False,
                "dep_exports_transitive_dep": False,
                "transitive_dep_neverlink": False,
                "expected_runtime_jars": [
                    "target_private-jarjar.jar",
                    "dep_private-jarjar.jar",
                    "transitive_dep_private-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target_private-jarjar-hjar.jar",
                ],
            },
            {
                "exports_dep": False,
                "dep_neverlink": False,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": False,
                "expected_runtime_jars": [
                    "target_private-jarjar.jar",
                    "dep_private-jarjar.jar",
                    "transitive_dep_private-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target_private-jarjar-hjar.jar",
                ],
            },
            {
                "exports_dep": False,
                "dep_neverlink": False,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": True,
                "expected_runtime_jars": [
                    "target_private-jarjar.jar",
                    "dep_private-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target_private-jarjar-hjar.jar",
                ],
            },
            {
                "exports_dep": False,
                "dep_neverlink": False,
                "dep_exports_transitive_dep": False,
                "transitive_dep_neverlink": True,
                "expected_runtime_jars": [
                    "target_private-jarjar.jar",
                    "dep_private-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target_private-jarjar-hjar.jar",
                ],
            },
            {
                "exports_dep": False,
                "dep_neverlink": True,
                "dep_exports_transitive_dep": False,
                "transitive_dep_neverlink": False,
                "expected_runtime_jars": [
                    "target_private-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target_private-jarjar-hjar.jar",
                ],
            },
            {
                "exports_dep": False,
                "dep_neverlink": True,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": False,
                "expected_runtime_jars": [
                    "target_private-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target_private-jarjar-hjar.jar",
                ],
            },
            {
                "exports_dep": False,
                "dep_neverlink": True,
                "dep_exports_transitive_dep": False,
                "transitive_dep_neverlink": True,
                "expected_runtime_jars": [
                    "target_private-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target_private-jarjar-hjar.jar",
                ],
            },
            {
                "exports_dep": False,
                "dep_neverlink": True,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": True,
                "expected_runtime_jars": [
                    "target_private-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target_private-jarjar-hjar.jar",
                ],
            },
            {
                "exports_dep": True,
                "dep_neverlink": False,
                "dep_exports_transitive_dep": False,
                "transitive_dep_neverlink": False,
                "expected_runtime_jars": [
                    "target_private-jarjar.jar",
                    "dep_private-jarjar.jar",
                    "transitive_dep_private-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target_private-jarjar-hjar.jar",
                    "dep_private-jarjar-hjar.jar",
                ],
            },
            {
                "exports_dep": True,
                "dep_neverlink": False,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": False,
                "expected_runtime_jars": [
                    "target_private-jarjar.jar",
                    "dep_private-jarjar.jar",
                    "transitive_dep_private-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target_private-jarjar-hjar.jar",
                    "dep_private-jarjar-hjar.jar",
                    "transitive_dep_private-jarjar-hjar.jar",
                ],
            },
            {
                "exports_dep": True,
                "dep_neverlink": False,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": True,
                "expected_error": "all exports of a target with srcs that is using jarjar_rules must also be deps",
            },
            {
                "exports_dep": True,
                "dep_neverlink": False,
                "dep_exports_transitive_dep": False,
                "transitive_dep_neverlink": True,
                "expected_runtime_jars": [
                    "target_private-jarjar.jar",
                    "dep_private-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target_private-jarjar-hjar.jar",
                    "dep_private-jarjar-hjar.jar",
                ],
            },
            {
                "exports_dep": True,
                "dep_neverlink": True,
                "dep_exports_transitive_dep": False,
                "transitive_dep_neverlink": False,
                "expected_error": "all exports of a target with srcs that is using jarjar_rules must also be deps",
            },
            {
                "exports_dep": True,
                "dep_neverlink": True,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": False,
                "expected_error": "all exports of a target with srcs that is using jarjar_rules must also be deps",
            },
            {
                "exports_dep": True,
                "dep_neverlink": True,
                "dep_exports_transitive_dep": False,
                "transitive_dep_neverlink": True,
                "expected_error": "all exports of a target with srcs that is using jarjar_rules must also be deps",
            },
            {
                "exports_dep": True,
                "dep_neverlink": True,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": True,
                "expected_error": "all exports of a target with srcs that is using jarjar_rules must also be deps",
            },
        ]
    ]

def _test_jarjar_exports_no_srcs():
    name = "test_jarjar_exports"
    dep_name = name + "_dep"
    target_name = name + "_target"
    test_name = name + "_test"

    java_library(
        name = dep_name,
        sdk_version = "current",
        srcs = ["A.java"],
        tags = ["manual"],
    )
    java_library(
        name = target_name,
        exports = [dep_name],
        jarjar_rules = "jarjar_rules.txt",
        sdk_version = "current",
        tags = ["manual"],
    )
    jarjar_test(
        name = test_name,
        target_under_test = target_name,
        expected_runtime_jars = [
            "build/bazel/rules/java/test_jarjar_exports_target/build/bazel/rules/java/libtest_jarjar_exports_target_private-jarjar.jar",
            "build/bazel/rules/java/test_jarjar_exports_target/build/bazel/rules/java/libtest_jarjar_exports_dep_private-jarjar.jar",
        ],
        expected_compile_jars = [
            "build/bazel/rules/java/test_jarjar_exports_target/build/bazel/rules/java/libtest_jarjar_exports_dep_private-jarjar-hjar.jar"
        ],
    )

    return [test_name]

def jarjar_test_suite(name):
    native.test_suite(
        name = name,
        tests = (
            _create_jarjar_tests() +
            _test_jarjar_exports_no_srcs()
        ),
    )
