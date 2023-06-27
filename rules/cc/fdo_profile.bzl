# fdo_profile macro is a workaround solution to allow wrapping configurable
# path to linkopts in cc_library_shared macro.
# TODO: Use native fdo_profile directly in cc_library_shared macro
# after one of these features are implemented
# 1. //command_line_option:fdo_profile is in cc link action b/261609769
# 2. FdoProfileProvider is available in Starlark
# 3. FdoProfile provides the profile as an output
def fdo_profile(name, profile, **_):
    # TODO: Pass kwargs('s target_compatible_with) to
    # fdo_profile and _single_file target to make sure
    # afdo only is used in device builds
    _single_file(
        name = name + "_file",
        path = profile,
    )

    native.fdo_profile(
        name = name,
        profile = profile,
    )

def _single_file_impl(ctx):
    return [
        DefaultInfo(files = depset(ctx.files.path)),
    ]

_single_file = rule(
    implementation = _single_file_impl,
    attrs = {
        "path": attr.label(
            allow_single_file = True,
        ),
    },
)
