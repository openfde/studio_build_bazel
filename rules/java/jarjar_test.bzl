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

def _jarjar_expected_absent_jars_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)

    transitive_runtime_jars = {
        jar.short_path: True
        for jar in target[JavaInfo].transitive_runtime_jars.to_list()
    }
    for jar in ctx.attr.expected_absent_runtime_jars:
        asserts.false(
            env,
            jar in transitive_runtime_jars,
            msg = "expected_absent jar %s found in transitive_runtime_jars %s" % (
                jar,
                transitive_runtime_jars.keys(),
            ),
        )

    compile_jars = {
        jar.short_path: True
        for jar in target[JavaInfo].compile_jars.to_list()
    }
    for jar in ctx.attr.expected_absent_compile_jars:
        asserts.false(
            env,
            jar in compile_jars,
            msg = "expected_absent jar %s found in compile_jars %s" % (
                jar,
                compile_jars.keys(),
            ),
        )

    return analysistest.end(env)

jarjar_expected_absent_jars_test = analysistest.make(
    _jarjar_expected_absent_jars_test_impl,
    attrs = {
        "expected_absent_runtime_jars": attr.string_list(
            mandatory = True,
        ),
        "expected_absent_compile_jars": attr.string_list(
            mandatory = True,
        ),
    },
)

def _test_jarjar_has_no_unexpected_jars(
        *,
        target_has_dep,
        target_exports_dep,
        target_srcs = ["A.java"],
        dep_neverlink,
        dep_has_transitive_dep,
        dep_exports_transitive_dep,
        transitive_dep_neverlink,
        expected_absent_runtime_jars = [],
        expected_absent_compile_jars = []):
    name = _setup_jarjar_test(
        test_name = "expected_absent_jars",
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
    jarjar_expected_absent_jars_test(
        name = test_name,
        target_under_test = target_name,
        expected_absent_runtime_jars = [
            "%s/%s/%s/lib%s_%s" % (
                native.package_name(),
                target_name,
                native.package_name(),
                name,
                jar_name,
            )
            for jar_name in expected_absent_runtime_jars
        ],
        expected_absent_compile_jars = [
            "%s/%s/%s/lib%s_%s" % (
                native.package_name(),
                target_name,
                native.package_name(),
                name,
                jar_name,
            )
            for jar_name in expected_absent_compile_jars
        ],
    )
    return test_name

def _test_jarjar_has_expected_jars(
        *,
        target_has_dep,
        target_exports_dep,
        target_srcs = ["A.java"],
        dep_neverlink,
        dep_has_transitive_dep,
        dep_exports_transitive_dep,
        transitive_dep_neverlink,
        expected_runtime_jars = [],
        expected_compile_jars = [],
        expected_error_message = None):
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

def _setup_jarjar_test(
        *,
        test_name,
        target_has_dep,
        target_exports_dep,
        target_srcs,
        dep_neverlink,
        dep_has_transitive_dep,
        dep_exports_transitive_dep,
        transitive_dep_neverlink):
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

def _test_jarjar_target_doesnt_export_dep():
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
        ]
    ]

def _test2_jarjar_target_doesnt_export_neverlink_dep():
    expected_runtime_jars = ["target_private-jarjar.jar"]
    expected_compile_jars = ["target_private-jarjar-hjar.jar"]
    return [
        _test_jarjar_has_expected_jars(**testcase)
        for testcase in [
            {
                "target_exports_dep": False,
                "dep_neverlink": True,
                "dep_exports_transitive_dep": dep_exports_transitive_dep,
                "transitive_dep_neverlink": transitive_dep_neverlink,
                "expected_runtime_jars": expected_runtime_jars,
                "expected_compile_jars": expected_compile_jars,
            }
            for dep_exports_transitive_dep in [True, False]
            for transitive_dep_neverlink in [True, False]
        ]
    ]

def _test_jarjar_target_exports_dep():
    return [
        _test_jarjar_has_expected_jars(**testcase)
        for testcase in [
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
        ]
    ]

def _test_jarjar_target_exports_neverlink_dep():
    expected_runtime_jars = ["target_private-jarjar.jar"]
    expected_compile_jars = ["target_private-jarjar-hjar.jar"]
    return [
        _test_jarjar_has_expected_jars(**testcase)
        for testcase in [
            {
                "target_exports_dep": True,
                "dep_neverlink": True,
                "dep_exports_transitive_dep": dep_exports_transitive_dep,
                "transitive_dep_neverlink": transitive_dep_neverlink,
                "expected_runtime_jars": expected_runtime_jars,
                "expected_compile_jars": expected_compile_jars,
            }
            for dep_exports_transitive_dep in [True, False]
            for transitive_dep_neverlink in [True, False]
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
                "expected_absent_runtime_jars": [
                    "transitive_dep_private-jarjar.jar",
                ],
                "expected_absent_compile_jars": [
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
                "expected_absent_runtime_jars": [
                    "dep_private-jarjar.jar",
                    "transitive_dep_private-jarjar.jar",
                ],
                "expected_absent_compile_jars": [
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

def _test_jarjar_target_with_srcs_and_exports_but_no_deps():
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
            "dep_neverlink": False,
            "dep_has_transitive_dep": True,
            "dep_exports_transitive_dep": False,
            "transitive_dep_neverlink": True,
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
            #_test_jarjar_target_exports_dep() +
            #_test_jarjar_target_exports_neverlink_dep() +
            #_test_jarjar_target_doesnt_export_dep() +
            #_test_jarjar_target_doesnt_export_neverlink_dep() +
            #_test_jarjar_dep_neverlink_is_not_jarjared() +
            #_test_jarjar_transitive_dep_neverlink_is_not_jarjared() +
            #_test_jarjar_target_with_srcs_and_exports_but_no_deps() +
            #_test_jarjar_target_with_no_srcs()
            #_tc() +
            _test_jarjar_exporting_neverlink() +
            _test_jarjar_with_linked_dep() +
            _test_jarjar_with_no_transitive_dep() +
            _test_jarjar_target_doesnt_export_neverlink_dep() +
            _test_jarjar_with_unexported_linked_dep() +
            _test_jarjar_target_exports_with_no_deps() +
            _test_jarjar_target_has_no_deps() +
            _test_jarjar_with_multiple_deps_and_exports_not_in_deps()
        ),
    )

def _tc():
    return [
        _test_jarjar_has_expected_jars(**testcase)
        for testcase in _tcs
    ]

def _test_jarjar_exporting_neverlink():
    """
    _test_jarjar_exporting_neverlink tests a series of cases where a neverlink
    dependency is added to the target. This is not a supported use case, so
    all variations of this result in failures.
    """
    return [
        _test_jarjar_has_expected_jars(
            **{
                "target_has_dep": target_has_dep,
                "target_exports_dep": True,
                "dep_neverlink": True,
                "dep_has_transitive_dep": dep_has_transitive_dep,
                "dep_exports_transitive_dep": dep_exports_transitive_dep,
                "transitive_dep_neverlink": transitive_dep_neverlink,
                "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
            }
        )
        for target_has_dep in [True, False]
        for dep_has_transitive_dep in [True, False]
        for dep_exports_transitive_dep in [True, False]
        for transitive_dep_neverlink in [True, False]
    ]

def _test_jarjar_with_linked_dep():
    """
    _test_jarjar_with_linked_dep tests a series of cases
    where a non-neverlink dependency is added to the target
    """
    return [
        _test_jarjar_has_expected_jars(**tc)
        for tc in [
            {
                "target_has_dep": True,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": True,
                "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
            },
            {
                "target_has_dep": True,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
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
                "target_has_dep": True,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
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
                "target_has_dep": True,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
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
        ]
    ]

def _test_jarjar_with_no_transitive_dep():
    """
    _test_jarjar_with_no_transitive_dep contains a collection of tests where a
    "transitive dep" is not included in the `deps` attribute of the "dep" target
    """
    return [
        _test_jarjar_has_expected_jars(**tc)
        for tc in [
            {
                "target_has_dep": True,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": False,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": True,
                "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
            },
            {
                "target_has_dep": True,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": False,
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
                "target_has_dep": True,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": False,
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
                "target_has_dep": True,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": False,
                "dep_exports_transitive_dep": False,
                "transitive_dep_neverlink": False,
                "expected_runtime_jars": [
                    "target_private-jarjar.jar",
                    "dep_private-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target_private-jarjar-hjar.jar",
                    "dep_private-jarjar-hjar.jar",
                ],
            },
        ]
    ]

def _test_jarjar_target_doesnt_export_neverlink_dep():
    return [
        _test_jarjar_has_expected_jars(**{
            "target_has_dep": True,
            "target_exports_dep": False,
            "dep_neverlink": True,
            "dep_has_transitive_dep": dep_has_transitive_dep,
            "dep_exports_transitive_dep": dep_exports_transitive_dep,
            "transitive_dep_neverlink": transitive_dep_neverlink,
            "expected_runtime_jars": [
                "target_private-jarjar.jar",
            ],
            "expected_compile_jars": [
                "target_private-jarjar-hjar.jar",
            ],
        })
        for dep_has_transitive_dep in [True, False]
        for dep_exports_transitive_dep in [True, False]
        for transitive_dep_neverlink in [True, False]
    ]

def _test_jarjar_with_unexported_linked_dep():
    """
    _test_jarjar_with_unexported_linked_dep contains test cases which cover
    the cases when a target has a non-export, non-neverlink dep
    """
    return [
        _test_jarjar_has_expected_jars(**tc)
        for tc in [
            {
                "target_has_dep": True,
                "target_exports_dep": False,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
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
                "target_has_dep": True,
                "target_exports_dep": False,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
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
                "target_has_dep": True,
                "target_exports_dep": False,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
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
                "target_has_dep": True,
                "target_exports_dep": False,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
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
                "target_has_dep": True,
                "target_exports_dep": False,
                "dep_neverlink": False,
                "dep_has_transitive_dep": False,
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
                "target_has_dep": True,
                "target_exports_dep": False,
                "dep_neverlink": False,
                "dep_has_transitive_dep": False,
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
                "target_has_dep": True,
                "target_exports_dep": False,
                "dep_neverlink": False,
                "dep_has_transitive_dep": False,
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
                "target_has_dep": True,
                "target_exports_dep": False,
                "dep_neverlink": False,
                "dep_has_transitive_dep": False,
                "dep_exports_transitive_dep": False,
                "transitive_dep_neverlink": False,
                "expected_runtime_jars": [
                    "target_private-jarjar.jar",
                    "dep_private-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target_private-jarjar-hjar.jar",
                ],
            },
        ]
    ]

def _test_jarjar_target_exports_with_no_deps():
    return [
        _test_jarjar_has_expected_jars(**tc)
        for tc in [
            {
                "target_has_dep": False,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": True,
                "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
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
                "target_has_dep": False,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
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
                "target_has_dep": False,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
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
                "target_has_dep": False,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": True,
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
                "target_has_dep": False,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": False,
                "dep_exports_transitive_dep": True,
                "transitive_dep_neverlink": True,
                "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
                "expected_runtime_jars": [
                    "target_private-jarjar.jar",
                    "dep_private-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target_private-jarjar-hjar.jar",
                    "dep_private-jarjar-hjar.jar",
                    "transitive_dep_private-jarjar-hjar.jar",
                ],
            },
            {
                "target_has_dep": False,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": False,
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
                "target_has_dep": False,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": False,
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
                "target_has_dep": False,
                "target_exports_dep": True,
                "dep_neverlink": False,
                "dep_has_transitive_dep": False,
                "dep_exports_transitive_dep": False,
                "transitive_dep_neverlink": False,
                "expected_runtime_jars": [
                    "target_private-jarjar.jar",
                    "dep_private-jarjar.jar",
                ],
                "expected_compile_jars": [
                    "target_private-jarjar-hjar.jar",
                    "dep_private-jarjar-hjar.jar",
                ],
            },
        ]
    ]

def _test_jarjar_target_has_no_deps():
    return [
        _test_jarjar_has_expected_jars(**{
            "target_has_dep": False,
            "target_exports_dep": False,
            "dep_neverlink": dep_neverlink,
            "dep_has_transitive_dep": dep_has_transitive_dep,
            "dep_exports_transitive_dep": dep_exports_transitive_dep,
            "transitive_dep_neverlink": transitive_dep_neverlink,
            "expected_runtime_jars": [
                "target_private-jarjar.jar",
            ],
            "expected_compile_jars": [
                "target_private-jarjar-hjar.jar",
            ],
        })
        for dep_neverlink in [True, False]
        for dep_has_transitive_dep in [True, False]
        for dep_exports_transitive_dep in [True, False]
        for transitive_dep_neverlink in [True, False]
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

_tcs = [
    # GROUP where
    #    target_exports_dep is True
    #    dep_neverlink is True
    {
        "target_has_dep": True,
        "target_exports_dep": True,
        "dep_neverlink": True,
        "dep_has_transitive_dep": True,
        "dep_exports_transitive_dep": True,
        "transitive_dep_neverlink": True,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
    },
    {
        "target_has_dep": True,
        "target_exports_dep": True,
        "dep_neverlink": True,
        "dep_has_transitive_dep": True,
        "dep_exports_transitive_dep": True,
        "transitive_dep_neverlink": False,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
    },
    {
        "target_has_dep": True,
        "target_exports_dep": True,
        "dep_neverlink": True,
        "dep_has_transitive_dep": True,
        "dep_exports_transitive_dep": False,
        "transitive_dep_neverlink": True,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
    },
    {
        "target_has_dep": True,
        "target_exports_dep": True,
        "dep_neverlink": True,
        "dep_has_transitive_dep": True,
        "dep_exports_transitive_dep": False,
        "transitive_dep_neverlink": False,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
    },

    # GROUP where
    #    dep_has_transitive_dep is False
    #    dep_neverlink is True
    #{
    #    "target_has_dep": True,
    #    "target_exports_dep": True,
    #    "dep_neverlink": True,
    #    "dep_has_transitive_dep": False,
    #    "dep_exports_transitive_dep": True,
    #    "transitive_dep_neverlink": True,
    #    "expected_runtime_jars": [
    #        "target_private-jarjar.jar",
    #    ],
    #    "expected_compile_jars": [
    #        "target_private-jarjar-hjar.jar",
    #        "dep_private-jarjar-hjar.jar",
    #    ],
    #},
    #{
    #    "target_has_dep": True,
    #    "target_exports_dep": True,
    #    "dep_neverlink": True,
    #    "dep_has_transitive_dep": False,
    #    "dep_exports_transitive_dep": True,
    #    "transitive_dep_neverlink": False,
    #    "expected_runtime_jars": [
    #        "target_private-jarjar.jar",
    #        "dep_private-jarjar.jar",
    #        "transitive_dep_private-jarjar.jar",
    #    ],
    #    "expected_compile_jars": [
    #        "target_private-jarjar-hjar.jar",
    #        "dep_private-jarjar-hjar.jar",
    #        "transitive_dep_private-jarjar-hjar.jar",
    #    ],
    #},
    #{
    #    "target_has_dep": True,
    #    "target_exports_dep": True,
    #    "dep_neverlink": True,
    #    "dep_has_transitive_dep": False,
    #    "dep_exports_transitive_dep": False,
    #    "transitive_dep_neverlink": True,
    #    "expected_runtime_jars": [
    #        "target_private-jarjar.jar",
    #        "dep_private-jarjar.jar",
    #        "transitive_dep_private-jarjar.jar",
    #    ],
    #    "expected_compile_jars": [
    #        "target_private-jarjar-hjar.jar",
    #        "dep_private-jarjar-hjar.jar",
    #        "transitive_dep_private-jarjar-hjar.jar",
    #    ],
    #},
    {
        "target_has_dep": True,
        "target_exports_dep": True,
        "dep_neverlink": True,
        "dep_has_transitive_dep": False,
        "dep_exports_transitive_dep": False,
        "transitive_dep_neverlink": False,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
        "expected_runtime_jars": [
            "target_private-jarjar.jar",
        ],
        "expected_compile_jars": [
            "target_private-jarjar-hjar.jar",
            "dep_private-jarjar-hjar.jar",
        ],
    },

    # NON-GROUP
    {
        "target_has_dep": True,
        "target_exports_dep": True,
        "dep_neverlink": False,
        "dep_has_transitive_dep": True,
        "dep_exports_transitive_dep": True,
        "transitive_dep_neverlink": True,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
        "expected_runtime_jars": [
            "target_private-jarjar.jar",
            "dep_private-jarjar.jar",
        ],
        "expected_compile_jars": [
            "target_private-jarjar-hjar.jar",
            "dep_private-jarjar-hjar.jar",
            "transitive_dep_private-hjar.jar",
            #? is this correct? don't jarjar transitive dep since it is neverlink?
        ],
    },
    {
        "target_has_dep": True,
        "target_exports_dep": True,
        "dep_neverlink": False,
        "dep_has_transitive_dep": True,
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
        "target_has_dep": True,
        "target_exports_dep": True,
        "dep_neverlink": False,
        "dep_has_transitive_dep": True,
        "dep_exports_transitive_dep": False,
        "transitive_dep_neverlink": True,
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
        "target_has_dep": True,
        "target_exports_dep": True,
        "dep_neverlink": False,
        "dep_has_transitive_dep": True,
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

    # GROUP where
    #    dep_has_transitive_dep is False
    #    dep_neverlink is False
    #{
    #    "target_has_dep": True,
    #    "target_exports_dep": True,
    #    "dep_neverlink": False,
    #    "dep_has_transitive_dep": False,
    #    "dep_exports_transitive_dep": True,
    #    "transitive_dep_neverlink": True,
    #    "expected_runtime_jars": [
    #        "target_private-jarjar.jar",
    #        "dep_private-jarjar.jar",
    #        "transitive_dep_private-jarjar.jar",
    #    ],
    #    "expected_compile_jars": [
    #        "target_private-jarjar-hjar.jar",
    #        "dep_private-jarjar-hjar.jar",
    #        "transitive_dep_private-jarjar-hjar.jar",
    #    ],
    #},
    #{
    #    "target_has_dep": True,
    #    "target_exports_dep": True,
    #    "dep_neverlink": False,
    #    "dep_has_transitive_dep": False,
    #    "dep_exports_transitive_dep": True,
    #    "transitive_dep_neverlink": False,
    #    "expected_runtime_jars": [
    #        "target_private-jarjar.jar",
    #        "dep_private-jarjar.jar",
    #        "transitive_dep_private-jarjar.jar",
    #    ],
    #    "expected_compile_jars": [
    #        "target_private-jarjar-hjar.jar",
    #        "dep_private-jarjar-hjar.jar",
    #        "transitive_dep_private-jarjar-hjar.jar",
    #    ],
    #},
    #{
    #    "target_has_dep": True,
    #    "target_exports_dep": True,
    #    "dep_neverlink": False,
    #    "dep_has_transitive_dep": False,
    #    "dep_exports_transitive_dep": False,
    #    "transitive_dep_neverlink": True,
    #    "expected_runtime_jars": [
    #        "target_private-jarjar.jar",
    #        "dep_private-jarjar.jar",
    #        "transitive_dep_private-jarjar.jar",
    #    ],
    #    "expected_compile_jars": [
    #        "target_private-jarjar-hjar.jar",
    #        "dep_private-jarjar-hjar.jar",
    #        "transitive_dep_private-jarjar-hjar.jar",
    #    ],
    #},
    {
        "target_has_dep": True,
        "target_exports_dep": True,
        "dep_neverlink": False,
        "dep_has_transitive_dep": False,
        "dep_exports_transitive_dep": False,
        "transitive_dep_neverlink": False,
        "expected_runtime_jars": [
            "target_private-jarjar.jar",
            "dep_private-jarjar.jar",
        ],
        "expected_compile_jars": [
            "target_private-jarjar-hjar.jar",
            "dep_private-jarjar-hjar.jar",
        ],
    },

    # GROUP where
    #    target_exports_dep is False
    #    dep_neverlink is True
    # there is only one compile/runtime jar here
    {
        "target_has_dep": True,
        "target_exports_dep": False,
        "dep_neverlink": True,
        "dep_has_transitive_dep": True,
        "dep_exports_transitive_dep": True,
        "transitive_dep_neverlink": True,
        "expected_runtime_jars": [
            "target_private-jarjar.jar",
        ],
        "expected_compile_jars": [
            "target_private-jarjar-hjar.jar",
        ],
    },
    #{
    #    "target_has_dep": True,
    #    "target_exports_dep": False,
    #    "dep_neverlink": True,
    #    "dep_has_transitive_dep": True,
    #    "dep_exports_transitive_dep": True,
    #    "transitive_dep_neverlink": False,
    #    "expected_runtime_jars": [
    #        "target_private-jarjar.jar",
    #    ],
    #    "expected_compile_jars": [
    #        "target_private-jarjar-hjar.jar",
    #    ],
    #},
    #{
    #    "target_has_dep": True,
    #    "target_exports_dep": False,
    #    "dep_neverlink": True,
    #    "dep_has_transitive_dep": True,
    #    "dep_exports_transitive_dep": False,
    #    "transitive_dep_neverlink": True,
    #    "expected_runtime_jars": [
    #        "target_private-jarjar.jar",
    #    ],
    #    "expected_compile_jars": [
    #        "target_private-jarjar-hjar.jar",
    #    ],
    #},
    #{
    #    "target_has_dep": True,
    #    "target_exports_dep": False,
    #    "dep_neverlink": True,
    #    "dep_has_transitive_dep": True,
    #    "dep_exports_transitive_dep": False,
    #    "transitive_dep_neverlink": False,
    #    "expected_runtime_jars": [
    #        "target_private-jarjar.jar",
    #        "dep_private-jarjar.jar",
    #        "transitive_dep_private-jarjar.jar",
    #    ],
    #    "expected_compile_jars": [
    #        "target_private-jarjar-hjar.jar",
    #        "dep_private-jarjar-hjar.jar",
    #        "transitive_dep_private-jarjar-hjar.jar",
    #    ],
    #},
    #{
    #    "target_has_dep": True,
    #    "target_exports_dep": False,
    #    "dep_neverlink": True,
    #    "dep_has_transitive_dep": False,
    #    "dep_exports_transitive_dep": True,
    #    "transitive_dep_neverlink": True,
    #    "expected_runtime_jars": [
    #        "target_private-jarjar.jar",
    #        "dep_private-jarjar.jar",
    #        "transitive_dep_private-jarjar.jar",
    #    ],
    #    "expected_compile_jars": [
    #        "target_private-jarjar-hjar.jar",
    #        "dep_private-jarjar-hjar.jar",
    #        "transitive_dep_private-jarjar-hjar.jar",
    #    ],
    #},
    #{
    #    "target_has_dep": True,
    #    "target_exports_dep": False,
    #    "dep_neverlink": True,
    #    "dep_has_transitive_dep": False,
    #    "dep_exports_transitive_dep": True,
    #    "transitive_dep_neverlink": False,
    #    "expected_runtime_jars": [
    #        "target_private-jarjar.jar",
    #        "dep_private-jarjar.jar",
    #        "transitive_dep_private-jarjar.jar",
    #    ],
    #    "expected_compile_jars": [
    #        "target_private-jarjar-hjar.jar",
    #        "dep_private-jarjar-hjar.jar",
    #        "transitive_dep_private-jarjar-hjar.jar",
    #    ],
    #},
    #{
    #    "target_has_dep": True,
    #    "target_exports_dep": False,
    #    "dep_neverlink": True,
    #    "dep_has_transitive_dep": False,
    #    "dep_exports_transitive_dep": False,
    #    "transitive_dep_neverlink": True,
    #    "expected_runtime_jars": [
    #        "target_private-jarjar.jar",
    #        "dep_private-jarjar.jar",
    #        "transitive_dep_private-jarjar.jar",
    #    ],
    #    "expected_compile_jars": [
    #        "target_private-jarjar-hjar.jar",
    #        "dep_private-jarjar-hjar.jar",
    #        "transitive_dep_private-jarjar-hjar.jar",
    #    ],
    #},
    #{
    #    "target_has_dep": True,
    #    "target_exports_dep": False,
    #    "dep_neverlink": True,
    #    "dep_has_transitive_dep": False,
    #    "dep_exports_transitive_dep": False,
    #    "transitive_dep_neverlink": False,
    #    "expected_runtime_jars": [
    #        "target_private-jarjar.jar",
    #        "dep_private-jarjar.jar",
    #        "transitive_dep_private-jarjar.jar",
    #    ],
    #    "expected_compile_jars": [
    #        "target_private-jarjar-hjar.jar",
    #        "dep_private-jarjar-hjar.jar",
    #        "transitive_dep_private-jarjar-hjar.jar",
    #    ],
    #},

    #NON-GROUP
    {
        "target_has_dep": True,
        "target_exports_dep": False,
        "dep_neverlink": False,
        "dep_has_transitive_dep": True,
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
        "target_has_dep": True,
        "target_exports_dep": False,
        "dep_neverlink": False,
        "dep_has_transitive_dep": True,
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
        "target_has_dep": True,
        "target_exports_dep": False,
        "dep_neverlink": False,
        "dep_has_transitive_dep": True,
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
        "target_has_dep": True,
        "target_exports_dep": False,
        "dep_neverlink": False,
        "dep_has_transitive_dep": True,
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
        "target_has_dep": True,
        "target_exports_dep": False,
        "dep_neverlink": False,
        "dep_has_transitive_dep": False,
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

    # GROUP where
    #    dep_has_transitive_dep is False
    #    dep_neverlink is False
    {
        "target_has_dep": True,
        "target_exports_dep": False,
        "dep_neverlink": False,
        "dep_has_transitive_dep": False,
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
        "target_has_dep": True,
        "target_exports_dep": False,
        "dep_neverlink": False,
        "dep_has_transitive_dep": False,
        "dep_exports_transitive_dep": False,
        "transitive_dep_neverlink": True,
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
        "target_has_dep": True,
        "target_exports_dep": False,
        "dep_neverlink": False,
        "dep_has_transitive_dep": False,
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
            "transitive_dep_private-jarjar-hjar.jar",
        ],
    },

    # GROUP with
    #     target_has_dep is False
    #     target_exports_dep is True
    #     dep_neverlink is True
    # so we have an error from trying to export a neverlink
    {
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": True,
        "dep_has_transitive_dep": True,
        "dep_exports_transitive_dep": True,
        "transitive_dep_neverlink": True,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
    },
    {
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": True,
        "dep_has_transitive_dep": True,
        "dep_exports_transitive_dep": True,
        "transitive_dep_neverlink": False,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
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
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": True,
        "dep_has_transitive_dep": True,
        "dep_exports_transitive_dep": False,
        "transitive_dep_neverlink": True,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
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
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": True,
        "dep_has_transitive_dep": True,
        "dep_exports_transitive_dep": False,
        "transitive_dep_neverlink": False,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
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
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": True,
        "dep_has_transitive_dep": False,
        "dep_exports_transitive_dep": True,
        "transitive_dep_neverlink": True,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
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
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": True,
        "dep_has_transitive_dep": False,
        "dep_exports_transitive_dep": True,
        "transitive_dep_neverlink": False,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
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
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": True,
        "dep_has_transitive_dep": False,
        "dep_exports_transitive_dep": False,
        "transitive_dep_neverlink": True,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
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
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": True,
        "dep_has_transitive_dep": False,
        "dep_exports_transitive_dep": False,
        "transitive_dep_neverlink": False,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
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

    # GROUP with
    #    target_has_dep is False
    #    target_exports_dep is True
    #    dep_neverlink is False
    # so these are just raw exports with no deps
    {
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": False,
        "dep_has_transitive_dep": True,
        "dep_exports_transitive_dep": True,
        "transitive_dep_neverlink": True,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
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
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": False,
        "dep_has_transitive_dep": True,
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
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": False,
        "dep_has_transitive_dep": True,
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
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": False,
        "dep_has_transitive_dep": True,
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
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": False,
        "dep_has_transitive_dep": False,
        "dep_exports_transitive_dep": True,
        "transitive_dep_neverlink": True,
        "expected_error_message": "cannot export a neverlink target when jarjar_rules are set",
        "expected_runtime_jars": [
            "target_private-jarjar.jar",
            "dep_private-jarjar.jar",
        ],
        "expected_compile_jars": [
            "target_private-jarjar-hjar.jar",
            "dep_private-jarjar-hjar.jar",
            "transitive_dep_private-jarjar-hjar.jar",
        ],
    },
    {
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": False,
        "dep_has_transitive_dep": False,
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
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": False,
        "dep_has_transitive_dep": False,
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
        "target_has_dep": False,
        "target_exports_dep": True,
        "dep_neverlink": False,
        "dep_has_transitive_dep": False,
        "dep_exports_transitive_dep": False,
        "transitive_dep_neverlink": False,
        "expected_runtime_jars": [
            "target_private-jarjar.jar",
            "dep_private-jarjar.jar",
        ],
        "expected_compile_jars": [
            "target_private-jarjar-hjar.jar",
            "dep_private-jarjar-hjar.jar",
        ],
    },

    # GROUP with
    #     target_has_dep is False
    #     target_exports_dep is False
    # so there is nothing from the transitive deps connected here
    {
        "target_has_dep": False,
        "target_exports_dep": False,
        "dep_neverlink": True,
        "dep_has_transitive_dep": True,
        "dep_exports_transitive_dep": True,
        "transitive_dep_neverlink": True,
        "expected_runtime_jars": [
            "target_private-jarjar.jar",
        ],
        "expected_compile_jars": [
            "target_private-jarjar-hjar.jar",
        ],
    },
    # {
    #     "target_has_dep": False,
    #     "target_exports_dep": False,
    #     "dep_neverlink": True,
    #     "dep_has_transitive_dep": True,
    #     "dep_exports_transitive_dep": True,
    #     "transitive_dep_neverlink": False,
    #     "expected_runtime_jars": [
    #         "target_private-jarjar.jar",
    #         "dep_private-jarjar.jar",
    #         "transitive_dep_private-jarjar.jar",
    #     ],
    #     "expected_compile_jars": [
    #         "target_private-jarjar-hjar.jar",
    #         "dep_private-jarjar-hjar.jar",
    #         "transitive_dep_private-jarjar-hjar.jar",
    #     ],
    # },
    # {
    #     "target_has_dep": False,
    #     "target_exports_dep": False,
    #     "dep_neverlink": True,
    #     "dep_has_transitive_dep": True,
    #     "dep_exports_transitive_dep": False,
    #     "transitive_dep_neverlink": True,
    #     "expected_runtime_jars": [
    #         "target_private-jarjar.jar",
    #         "dep_private-jarjar.jar",
    #         "transitive_dep_private-jarjar.jar",
    #     ],
    #     "expected_compile_jars": [
    #         "target_private-jarjar-hjar.jar",
    #         "dep_private-jarjar-hjar.jar",
    #         "transitive_dep_private-jarjar-hjar.jar",
    #     ],
    # },
    # {
    #     "target_has_dep": False,
    #     "target_exports_dep": False,
    #     "dep_neverlink": True,
    #     "dep_has_transitive_dep": True,
    #     "dep_exports_transitive_dep": False,
    #     "transitive_dep_neverlink": False,
    #     "expected_runtime_jars": [
    #         "target_private-jarjar.jar",
    #         "dep_private-jarjar.jar",
    #         "transitive_dep_private-jarjar.jar",
    #     ],
    #     "expected_compile_jars": [
    #         "target_private-jarjar-hjar.jar",
    #         "dep_private-jarjar-hjar.jar",
    #         "transitive_dep_private-jarjar-hjar.jar",
    #     ],
    # },
    # {
    #     "target_has_dep": False,
    #     "target_exports_dep": False,
    #     "dep_neverlink": True,
    #     "dep_has_transitive_dep": False,
    #     "dep_exports_transitive_dep": True,
    #     "transitive_dep_neverlink": True,
    #     "expected_runtime_jars": [
    #         "target_private-jarjar.jar",
    #         "dep_private-jarjar.jar",
    #         "transitive_dep_private-jarjar.jar",
    #     ],
    #     "expected_compile_jars": [
    #         "target_private-jarjar-hjar.jar",
    #         "dep_private-jarjar-hjar.jar",
    #         "transitive_dep_private-jarjar-hjar.jar",
    #     ],
    # },
    # {
    #     "target_has_dep": False,
    #     "target_exports_dep": False,
    #     "dep_neverlink": True,
    #     "dep_has_transitive_dep": False,
    #     "dep_exports_transitive_dep": True,
    #     "transitive_dep_neverlink": False,
    #     "expected_runtime_jars": [
    #         "target_private-jarjar.jar",
    #         "dep_private-jarjar.jar",
    #         "transitive_dep_private-jarjar.jar",
    #     ],
    #     "expected_compile_jars": [
    #         "target_private-jarjar-hjar.jar",
    #         "dep_private-jarjar-hjar.jar",
    #         "transitive_dep_private-jarjar-hjar.jar",
    #     ],
    # },
    # {
    #     "target_has_dep": False,
    #     "target_exports_dep": False,
    #     "dep_neverlink": True,
    #     "dep_has_transitive_dep": False,
    #     "dep_exports_transitive_dep": False,
    #     "transitive_dep_neverlink": True,
    #     "expected_runtime_jars": [
    #         "target_private-jarjar.jar",
    #         "dep_private-jarjar.jar",
    #         "transitive_dep_private-jarjar.jar",
    #     ],
    #     "expected_compile_jars": [
    #         "target_private-jarjar-hjar.jar",
    #         "dep_private-jarjar-hjar.jar",
    #         "transitive_dep_private-jarjar-hjar.jar",
    #     ],
    # },
    # {
    #     "target_has_dep": False,
    #     "target_exports_dep": False,
    #     "dep_neverlink": True,
    #     "dep_has_transitive_dep": False,
    #     "dep_exports_transitive_dep": False,
    #     "transitive_dep_neverlink": False,
    #     "expected_runtime_jars": [
    #         "target_private-jarjar.jar",
    #         "dep_private-jarjar.jar",
    #         "transitive_dep_private-jarjar.jar",
    #     ],
    #     "expected_compile_jars": [
    #         "target_private-jarjar-hjar.jar",
    #         "dep_private-jarjar-hjar.jar",
    #         "transitive_dep_private-jarjar-hjar.jar",
    #     ],
    # },
    # {
    #     "target_has_dep": False,
    #     "target_exports_dep": False,
    #     "dep_neverlink": False,
    #     "dep_has_transitive_dep": True,
    #     "dep_exports_transitive_dep": True,
    #     "transitive_dep_neverlink": True,
    #     "expected_runtime_jars": [
    #         "target_private-jarjar.jar",
    #         "dep_private-jarjar.jar",
    #         "transitive_dep_private-jarjar.jar",
    #     ],
    #     "expected_compile_jars": [
    #         "target_private-jarjar-hjar.jar",
    #         "dep_private-jarjar-hjar.jar",
    #         "transitive_dep_private-jarjar-hjar.jar",
    #     ],
    # },
    # {
    #     "target_has_dep": False,
    #     "target_exports_dep": False,
    #     "dep_neverlink": False,
    #     "dep_has_transitive_dep": True,
    #     "dep_exports_transitive_dep": True,
    #     "transitive_dep_neverlink": False,
    #     "expected_runtime_jars": [
    #         "target_private-jarjar.jar",
    #         "dep_private-jarjar.jar",
    #         "transitive_dep_private-jarjar.jar",
    #     ],
    #     "expected_compile_jars": [
    #         "target_private-jarjar-hjar.jar",
    #         "dep_private-jarjar-hjar.jar",
    #         "transitive_dep_private-jarjar-hjar.jar",
    #     ],
    # },
    # {
    #     "target_has_dep": False,
    #     "target_exports_dep": False,
    #     "dep_neverlink": False,
    #     "dep_has_transitive_dep": True,
    #     "dep_exports_transitive_dep": False,
    #     "transitive_dep_neverlink": True,
    #     "expected_runtime_jars": [
    #         "target_private-jarjar.jar",
    #         "dep_private-jarjar.jar",
    #         "transitive_dep_private-jarjar.jar",
    #     ],
    #     "expected_compile_jars": [
    #         "target_private-jarjar-hjar.jar",
    #         "dep_private-jarjar-hjar.jar",
    #         "transitive_dep_private-jarjar-hjar.jar",
    #     ],
    # },
    # {
    #     "target_has_dep": False,
    #     "target_exports_dep": False,
    #     "dep_neverlink": False,
    #     "dep_has_transitive_dep": True,
    #     "dep_exports_transitive_dep": False,
    #     "transitive_dep_neverlink": False,
    #     "expected_runtime_jars": [
    #         "target_private-jarjar.jar",
    #         "dep_private-jarjar.jar",
    #         "transitive_dep_private-jarjar.jar",
    #     ],
    #     "expected_compile_jars": [
    #         "target_private-jarjar-hjar.jar",
    #         "dep_private-jarjar-hjar.jar",
    #         "transitive_dep_private-jarjar-hjar.jar",
    #     ],
    # },
    # {
    #     "target_has_dep": False,
    #     "target_exports_dep": False,
    #     "dep_neverlink": False,
    #     "dep_has_transitive_dep": False,
    #     "dep_exports_transitive_dep": True,
    #     "transitive_dep_neverlink": True,
    #     "expected_runtime_jars": [
    #         "target_private-jarjar.jar",
    #         "dep_private-jarjar.jar",
    #         "transitive_dep_private-jarjar.jar",
    #     ],
    #     "expected_compile_jars": [
    #         "target_private-jarjar-hjar.jar",
    #         "dep_private-jarjar-hjar.jar",
    #         "transitive_dep_private-jarjar-hjar.jar",
    #     ],
    # },
    # {
    #     "target_has_dep": False,
    #     "target_exports_dep": False,
    #     "dep_neverlink": False,
    #     "dep_has_transitive_dep": False,
    #     "dep_exports_transitive_dep": True,
    #     "transitive_dep_neverlink": False,
    #     "expected_runtime_jars": [
    #         "target_private-jarjar.jar",
    #         "dep_private-jarjar.jar",
    #         "transitive_dep_private-jarjar.jar",
    #     ],
    #     "expected_compile_jars": [
    #         "target_private-jarjar-hjar.jar",
    #         "dep_private-jarjar-hjar.jar",
    #         "transitive_dep_private-jarjar-hjar.jar",
    #     ],
    # },
    # {
    #     "target_has_dep": False,
    #     "target_exports_dep": False,
    #     "dep_neverlink": False,
    #     "dep_has_transitive_dep": False,
    #     "dep_exports_transitive_dep": False,
    #     "transitive_dep_neverlink": True,
    #     "expected_runtime_jars": [
    #         "target_private-jarjar.jar",
    #         "dep_private-jarjar.jar",
    #         "transitive_dep_private-jarjar.jar",
    #     ],
    #     "expected_compile_jars": [
    #         "target_private-jarjar-hjar.jar",
    #         "dep_private-jarjar-hjar.jar",
    #         "transitive_dep_private-jarjar-hjar.jar",
    #     ],
    # },
    # {
    #     "target_has_dep": False,
    #     "target_exports_dep": False,
    #     "dep_neverlink": False,
    #     "dep_has_transitive_dep": False,
    #     "dep_exports_transitive_dep": False,
    #     "transitive_dep_neverlink": False,
    #     "expected_runtime_jars": [
    #         "target_private-jarjar.jar",
    #         "dep_private-jarjar.jar",
    #         "transitive_dep_private-jarjar.jar",
    #     ],
    #     "expected_compile_jars": [
    #         "target_private-jarjar-hjar.jar",
    #         "dep_private-jarjar-hjar.jar",
    #         "transitive_dep_private-jarjar-hjar.jar",
    #     ],
    # },

    ## STILL NEEDED
    # - target with multiple deps and exports not in deps
    # - target without srcs
]
