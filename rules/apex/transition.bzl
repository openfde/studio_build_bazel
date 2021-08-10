def _impl(settings, attr):
    return {
        "//build/bazel/rules/apex:apex_name" : attr.name,
        "//build/bazel/rules/apex:min_sdk_version" : attr.min_sdk_version,
    }

apex_transition = transition(
    implementation = _impl,
    inputs = [],
    outputs = [
        "//build/bazel/rules/apex:apex_name",
        "//build/bazel/rules/apex:min_sdk_version",
    ]
)
