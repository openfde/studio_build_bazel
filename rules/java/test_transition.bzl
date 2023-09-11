load("//build/bazel/rules/java:sdk_transition.bzl", "sdk_transition")

def _test_transition_rdep_impl(_):
    pass

test_transition_rdep = rule(
    implementation = _test_transition_rdep_impl,
    cfg = sdk_transition,
    attrs = {
        # @unused
        "export": attr.label(
            cfg = sdk_transition,
        ),
        # @unused
        "sdk_version": attr.string(),
        # @unused
        "java_version": attr.int(),
        "_allowlist_function_transition": attr.label(
            default = "@bazel_tools//tools/allowlists/function_transition_allowlist",
        ),
    },
)

def _test_transition_rule_impl(_):
    print("We should see this when the transition is not applied")

test_transition_rule = rule(
    implementation = _test_transition_rule_impl,
    cfg = sdk_transition,
    attrs = {
        # @unused
        "sdk_version": attr.string(),
        # @unused
        "java_version": attr.int(),
        # @unused
        "_sdk_version_kind": attr.label(
            default = "//build/bazel/rules/java/sdk:kind",
        ),
        "_allowlist_function_transition": attr.label(
            default = "@bazel_tools//tools/allowlists/function_transition_allowlist",
        ),
    },
)
