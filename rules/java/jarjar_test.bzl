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

load("@bazel_skylib//lib:sets.bzl", "sets")
load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load("//build/bazel/rules/test_common:rules.bzl", "expect_failure_test")
load(":library.bzl", "java_library")

def _jarjar_expected_jars_test_impl(ctx):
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

jarjar_expected_jars_test = analysistest.make(
    _jarjar_expected_jars_test_impl,
    attrs = {
        "expected_runtime_jars": attr.string_list(
            mandatory = True,
        ),
        "expected_compile_jars": attr.string_list(
            mandatory = True,
        ),
    },
)

def _test_jarjar_has_expected_jars(
        *,
        target_dep_is_in_deps,
        target_exports_dep,
        dep_neverlink,
        dep_has_transitive_dep = False,
        dep_exports_transitive_dep = False,
        transitive_dep_neverlink = False,
        expected_error_message = None,
        expected_runtime_jars = [],
        expected_compile_jars = []):
    name = "jarjar_has_expected_jars"
    if target_dep_is_in_deps:
        name += "-target_dep_is_in_deps"
    if target_exports_dep:
        name += "-target_exports_dep"
    if dep_neverlink:
        name += "-dep_neverlink"
    if dep_has_transitive_dep:
        name += "-dep_has_transitive_dep"
    if dep_exports_transitive_dep:
        name += "-dep_exports_transitive_dep"
    if transitive_dep_neverlink:
        name += "-transitive_dep_neverlink"

    transitive_dep_name = name + "_transitive_dep"
    dep_name = name + "_dep"

    java_library(
        name = transitive_dep_name,
        neverlink = transitive_dep_neverlink,
        sdk_version = "current",
        srcs = ["A.java"],
        tags = ["manual"],
    )
    java_library(
        name = dep_name,
        deps = [transitive_dep_name] if dep_has_transitive_dep else [],
        exports = (
            [transitive_dep_name] if dep_exports_transitive_dep else []
        ),
        neverlink = dep_neverlink,
        sdk_version = "current",
        srcs = ["A.java"],
        tags = ["manual"],
    )
    java_library(
        name = name + "_target",
        deps = [dep_name] if target_dep_is_in_deps else [],
        exports = [dep_name] if target_exports_dep else [],
        jarjar_rules = "jarjar_rules.txt",
        sdk_version = "current",
        srcs = ["A.java"],
        tags = ["manual"],
    )

    target_name = name + "_target"
    test_name = name + "_test"
    if expected_error_message:
        expect_failure_test(
            name = test_name,
            target_under_test = target_name,
            failure_message = expected_error_message,
        )
    else:
        jarjar_expected_jars_test(
            name = test_name,
            target_under_test = target_name,
            expected_runtime_jars = [
                "%s/%s/%s/lib%s_%s" % (
                    native.package_name(),
                    target_name,
                    native.package_name(),
                    name,
                    jar_name,
                )
                for jar_name in expected_runtime_jars
            ],
            expected_compile_jars = [
                "%s/%s/%s/lib%s_%s" % (
                    native.package_name(),
                    target_name,
                    native.package_name(),
                    name,
                    jar_name,
                )
                for jar_name in expected_compile_jars
            ],
        )

    return test_name

def _test_jarjar_with_dep_in_deps_attribute():
    return [
        _test_jarjar_has_expected_jars(**tc)
        for tc in [
            {
                "target_dep_is_in_deps": True,
                "target_exports_dep": False,
                "dep_neverlink": False,
                "expected_runtime_jars": [
                    "target-jarjar.jar",
                    "dep-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target-hjar-jarjar.jar",
                ],
            },
            {
                "target_dep_is_in_deps": True,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "expected_runtime_jars": [
                    "target-jarjar.jar",
                    "dep-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target-hjar-jarjar.jar",
                    "dep-hjar-jarjar.jar",
                ],
            },
            {
                "target_dep_is_in_deps": True,
                "target_exports_dep": False,
                "dep_neverlink": True,
                "expected_runtime_jars": [
                    "target-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target-hjar-jarjar.jar",
                ],
            },
        ]
    ]

def _test_jarjar_exporting_neverlink():
    """docstring

    _test_jarjar_exporting_neverlink tests a when a neverlink dependency
    is exported by the target. This is not a supported use case.
    """
    return [
        _test_jarjar_has_expected_jars(**{
            "target_dep_is_in_deps": True,
            "target_exports_dep": True,
            "dep_neverlink": True,
            "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
        }),
        _test_jarjar_has_expected_jars(**{
            "target_dep_is_in_deps": False,
            "target_exports_dep": True,
            "dep_neverlink": True,
            "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
        }),
    ]

def _test_jarjar_with_non_neverlink_dep_and_transitive_dep():
    return [
        _test_jarjar_has_expected_jars(**tc)
        for tc in [
            {
                "target_dep_is_in_deps": True,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": False,
                "expected_runtime_jars": [
                    "target-jarjar.jar",
                    "dep-jarjar.jar",
                    "transitive_dep-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target-hjar-jarjar.jar",
                    "dep-hjar-jarjar.jar",
                    "transitive_dep-hjar-jarjar.jar",
                ],
            },
            {
                "target_dep_is_in_deps": True,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
                "dep_exports_transitive_dep": False,
                "transitive_dep_neverlink": False,
                "expected_runtime_jars": [
                    "target-jarjar.jar",
                    "dep-jarjar.jar",
                    "transitive_dep-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target-hjar-jarjar.jar",
                    "dep-hjar-jarjar.jar",
                ],
            },
            {
                "target_dep_is_in_deps": True,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": False,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": False,
                "expected_runtime_jars": [
                    "target-jarjar.jar",
                    "dep-jarjar.jar",
                    "transitive_dep-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target-hjar-jarjar.jar",
                    "dep-hjar-jarjar.jar",
                    "transitive_dep-hjar-jarjar.jar",
                ],
            },
            {
                "target_dep_is_in_deps": True,
                "target_exports_dep": False,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": False,
                "expected_runtime_jars": [
                    "target-jarjar.jar",
                    "dep-jarjar.jar",
                    "transitive_dep-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target-hjar-jarjar.jar",
                ],
            },
        ]
    ]

def _test_jarjar_with_neverlink_dep_and_transitive_dep():
    return [
        _test_jarjar_has_expected_jars(**tc)
        for tc in [
            {
                "target_dep_is_in_deps": True,
                "target_exports_dep": False,
                "dep_neverlink": True,
                "dep_has_transitive_dep": True,
                "dep_exports_transitive_dep": False,
                "expected_runtime_jars": [
                    "target-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target-hjar-jarjar.jar",
                ],
            },
            {
                "target_dep_is_in_deps": True,
                "target_exports_dep": False,
                "dep_neverlink": True,
                "dep_has_transitive_dep": True,
                "dep_exports_transitive_dep": True,
                "expected_runtime_jars": [
                    "target-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target-hjar-jarjar.jar",
                ],
            },
            {
                "target_dep_is_in_deps": True,
                "target_exports_dep": False,
                "dep_neverlink": True,
                "dep_has_transitive_dep": False,
                "dep_exports_transitive_dep": True,
                "expected_runtime_jars": [
                    "target-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target-hjar-jarjar.jar",
                ],
            },
        ]
    ]

def _test_jarjar_exports_with_empty_deps():
    """docstring

    _test_jarjar_exports_with_empty_deps contains a collection of tests where a
    dep is not included in the `deps` attribute, but it is in the `exports`
    attribute
    """
    return [
        _test_jarjar_has_expected_jars(**tc)
        for tc in [
            {
                "target_dep_is_in_deps": False,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "expected_runtime_jars": [
                    "target-jarjar.jar",
                    "dep-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target-hjar-jarjar.jar",
                    "dep-hjar-jarjar.jar",
                ],
            },
            {
                "target_dep_is_in_deps": False,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
                "dep_exports_transitive_dep": False,
                "transitive_dep_neverlink": False,
                "expected_runtime_jars": [
                    "target-jarjar.jar",
                    "dep-jarjar.jar",
                    "transitive_dep-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target-hjar-jarjar.jar",
                    "dep-hjar-jarjar.jar",
                ],
            },
            {
                "target_dep_is_in_deps": False,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": False,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": False,
                "expected_runtime_jars": [
                    "target-jarjar.jar",
                    "dep-jarjar.jar",
                    "transitive_dep-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target-hjar-jarjar.jar",
                    "dep-hjar-jarjar.jar",
                    "transitive_dep-hjar-jarjar.jar",
                ],
            },
        ]
    ]

def _test_jarjar_target_has_no_deps():
    return [
        _test_jarjar_has_expected_jars(**{
            "target_dep_is_in_deps": False,
            "target_exports_dep": False,
            "dep_neverlink": False,
            "dep_has_transitive_dep": False,
            "dep_exports_transitive_dep": False,
            "transitive_dep_neverlink": False,
            "expected_runtime_jars": [
                "target-jarjar.jar",
            ],
            "expected_compile_jars": [
                "target-hjar-jarjar.jar",
            ],
        }),
    ]

def _test_jarjar_with_multiple_deps_and_exports_not_in_deps():
    name = "jarjar_with_multiple_deps_and_exports_not_in_deps"
    dep_name = name + "_dep"
    export_name = name + "_export"
    test_name = name + "_test"

    java_library(
        name = dep_name,
        sdk_version = "current",
        srcs = ["A.java"],
        tags = ["manual"],
    )
    java_library(
        name = export_name,
        sdk_version = "current",
        srcs = ["A.java"],
        tags = ["manual"],
    )
    java_library(
        name = name,
        deps = [dep_name],
        exports = [export_name],
        jarjar_rules = "jarjar_rules.txt",
        sdk_version = "current",
        srcs = ["A.java"],
        tags = ["manual"],
    )
    expect_failure_test(
        name = test_name,
        target_under_test = name,
        failure_message = "if jarjar_rules are set and any deps exist, then all exported JARs must be in deps",
    )

    return [test_name]

def jarjar_test_suite(name):
    native.test_suite(
        name = name,
        tests = (
            _test_jarjar_with_dep_in_deps_attribute() +
            _test_jarjar_exporting_neverlink() +
            _test_jarjar_with_non_neverlink_dep_and_transitive_dep() +
            _test_jarjar_with_neverlink_dep_and_transitive_dep() +
            _test_jarjar_exports_with_empty_deps() +
            _test_jarjar_target_has_no_deps() +
            _test_jarjar_with_multiple_deps_and_exports_not_in_deps()
        ),
    )
