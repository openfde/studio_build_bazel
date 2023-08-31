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

def _jarjar_unexpected_jars_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)

    transitive_runtime_jars = {
        jar.short_path: True
        for jar in target[JavaInfo].transitive_runtime_jars.to_list()
    }
    for jar in ctx.attr.unexpected_runtime_jars:
        asserts.false(
            env,
            jar in transitive_runtime_jars,
            msg = "unexpected jar %s found in transitive_runtime_jars %s" % (
                jar,
                transitive_runtime_jars.keys(),
            ),
        )

    compile_jars = {
        jar.short_path: True
        for jar in target[JavaInfo].compile_jars.to_list()
    }
    for jar in ctx.attr.unexpected_compile_jars:
        asserts.false(
            env,
            jar in compile_jars,
            msg = "unexpected jar %s found in compile_jars %s" % (
                jar,
                compile_jars.keys(),
            ),
        )

    return analysistest.end(env)

jarjar_unexpected_jars_test = analysistest.make(
    _jarjar_unexpected_jars_test_impl,
    attrs = {
        "unexpected_runtime_jars": attr.string_list(
            mandatory = True,
        ),
        "unexpected_compile_jars": attr.string_list(
            mandatory = True,
        ),
    },
)

def _test_jarjar_has_no_unexpected_jars(
        *,
        target_has_dep = True,
        target_exports_dep = False,
        target_srcs = ["A.java"],
        dep_neverlink = False,
        dep_has_transitive_dep = True,
        dep_exports_transitive_dep = False,
        transitive_dep_neverlink = False,
        unexpected_runtime_jars = [],
        unexpected_compile_jars = []):
    name = _setup_jarjar_test(
        test_name = "unexpected_jars",
        target_has_dep = target_has_dep,
        target_exports_dep = target_exports_dep,
        target_srcs = target_srcs,
        transitive_dep_neverlink = transitive_dep_neverlink,
        dep_neverlink = dep_neverlink,
        dep_has_transitive_dep = dep_has_transitive_dep,
        dep_exports_transitive_dep = dep_exports_transitive_dep,
    )

    target_name = name + "_target"
    test_name = target_name + "_test"
    jarjar_unexpected_jars_test(
        name = test_name,
        target_under_test = target_name,
        unexpected_runtime_jars = [
            "%s/%s/%s/lib%s_%s" % (
                native.package_name(),
                target_name,
                native.package_name(),
                name,
                jar_name,
            )
            for jar_name in unexpected_runtime_jars
        ],
        unexpected_compile_jars = [
            "%s/%s/%s/lib%s_%s" % (
                native.package_name(),
                target_name,
                native.package_name(),
                name,
                jar_name,
            )
            for jar_name in unexpected_compile_jars
        ],
    )
    return test_name

def _test_jarjar_has_expected_jars(
        *,
        target_has_dep = True,
        target_exports_dep = False,
        target_srcs = ["A.java"],
        dep_neverlink = False,
        dep_has_transitive_dep = True,
        dep_exports_transitive_dep = False,
        transitive_dep_neverlink = False,
        expected_runtime_jars = [],
        expected_compile_jars = []):
    name = _setup_jarjar_test(
        test_name = "expected_jars",
        target_has_dep = target_has_dep,
        target_exports_dep = target_exports_dep,
        target_srcs = target_srcs,
        transitive_dep_neverlink = transitive_dep_neverlink,
        dep_neverlink = dep_neverlink,
        dep_has_transitive_dep = dep_has_transitive_dep,
        dep_exports_transitive_dep = dep_exports_transitive_dep,
    )

    target_name = name + "_target"
    test_name = name + "_test"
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

def _setup_jarjar_test(
        *,
        test_name,
        target_has_dep = True,
        target_exports_dep = False,
        target_srcs = ["A.java"],
        dep_neverlink = False,
        dep_has_transitive_dep = True,
        dep_exports_transitive_dep = False,
        transitive_dep_neverlink = False,
        expected_runtime_jars = [],
        expected_compile_jars = [],
        unexpected_runtime_jars = [],
        unexpected_compile_jars = []):
    name = "jarjar_" + test_name
    if target_has_dep:
        name += "-target_has_dep"
    if target_exports_dep:
        name += "-target_exports_dep"
    if not target_srcs:
        name += "-no_target_srcs"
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
        deps = [dep_name] if target_has_dep else [],
        exports = [dep_name] if target_exports_dep else [],
        jarjar_rules = "jarjar_rules.txt",
        sdk_version = "current",
        srcs = target_srcs,
        tags = ["manual"],
    )

    return name

def _test_jarjar_target_has_dep_and_transitive_dep():
    # this test covers all cases of exports and neverlink when a target has a dep and transitive dep
    return [
        _test_jarjar_has_expected_jars(**testcase)
        for testcase in [
            {
                "target_exports_dep": False,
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
                "target_exports_dep": False,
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
                "target_exports_dep": False,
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
                "target_exports_dep": False,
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
                "target_exports_dep": False,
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
                "target_exports_dep": False,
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
                "target_exports_dep": False,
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
                "target_exports_dep": False,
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
                "target_exports_dep": True,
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
                "target_exports_dep": True,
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
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_exports_transitive_dep": True,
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
                "target_exports_dep": True,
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
                "target_exports_dep": True,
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
                "target_exports_dep": True,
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
                "target_exports_dep": True,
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
                "target_exports_dep": True,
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
        ]
    ]

def _test_jarjar_transitive_dep_neverlink_is_not_jarjared():
    return [
        _test_jarjar_has_no_unexpected_jars(**testcase)
        for testcase in [
            {
                "target_exports_dep": target_exports_dep,
                "dep_neverlink": dep_neverlink,
                "dep_exports_transitive_dep": dep_exports_transitive_dep,
                "transitive_dep_neverlink": True,
                "unexpected_runtime_jars": [
                    "transitive_dep_private-jarjar.jar",
                ],
                "unexpected_compile_jars": [
                    "transitive_dep_private-jarjar-hjar.jar",
                    "transitive_dep_private-jarjar-ijar.jar",
                ],
            }
            for target_exports_dep in [True, False]
            for dep_neverlink in [False]  # true case covered in _test_jarjar_dep_neverlink_is_not_jarjared()
            for dep_exports_transitive_dep in [True, False]
        ]
    ]

def _test_jarjar_dep_neverlink_is_not_jarjared():
    return [
        _test_jarjar_has_no_unexpected_jars(**testcase)
        for testcase in [
            {
                "target_exports_dep": target_exports_dep,
                "dep_neverlink": True,
                "dep_exports_transitive_dep": dep_exports_transitive_dep,
                "transitive_dep_neverlink": transitive_dep_neverlink,
                "unexpected_runtime_jars": [
                    "dep_private-jarjar.jar",
                    "transitive_dep_private-jarjar.jar",
                ],
                "unexpected_compile_jars": [
                    "dep_private-jarjar-hjar.jar",
                    "dep_private-jarjar-ijar.jar",
                    "transitive_dep_private-jarjar-hjar.jar",
                    "transitive_dep_private-jarjar-ijar.jar",
                ],
            }
            for target_exports_dep in [True, False]
            for dep_exports_transitive_dep in [True, False]
            for transitive_dep_neverlink in [True, False]
        ]
    ]

def _test_jarjar_target_with_no_deps():
    return [
        _test_jarjar_has_expected_jars(**{
            "target_has_dep": False,
            "target_exports_dep": True,
            "dep_has_transitive_dep": False,
            "expected_runtime_jars": [
                "target_private-jarjar.jar",
                "dep_private-jarjar.jar",
            ],
            "expected_compile_jars": [
                "target_private-jarjar-hjar.jar",
                "dep_private-jarjar-hjar.jar",
            ],
        }),
        _test_jarjar_has_expected_jars(**{
            "target_has_dep": False,
            "dep_has_transitive_dep": False,
            "expected_runtime_jars": [
                "target_private-jarjar.jar",
            ],
            "expected_compile_jars": [
                "target_private-jarjar-hjar.jar",
            ],
        }),
    ]

def _test_jarjar_target_with_no_srcs():
    return [
        _test_jarjar_has_expected_jars(**{
            "target_has_dep": False,
            "target_exports_dep": True,
            "target_srcs": [],
            "dep_has_transitive_dep": False,
            "expected_runtime_jars": [
                "target_private-jarjar.jar",
                "dep_private-jarjar.jar",
            ],
            "expected_compile_jars": [
                "dep_private-jarjar-hjar.jar",
            ],
        }),
    ]

def jarjar_test_suite(name):
    native.test_suite(
        name = name,
        tests = (
            _test_jarjar_target_has_dep_and_transitive_dep() +
            _test_jarjar_dep_neverlink_is_not_jarjared() +
            _test_jarjar_transitive_dep_neverlink_is_not_jarjared() +
            _test_jarjar_target_with_no_deps() +
            _test_jarjar_target_with_no_srcs()
        ),
    )
