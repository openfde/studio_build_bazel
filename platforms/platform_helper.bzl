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

# platform_helper.bzl defines a platform_helper rule, and several
# utility functions that accept an instance of that rule and return
# information about the target platform. One instance of the platform_helper
# rule is defined in //build/bazel/platforms:platform_helper. All rules
# that need it can depend on that target, and then call the helper
# functions by doing something like `is_target_linux(ctx.attr._platform_helper)`.

_name_to_constraint = {
    "_x86_constraint": "//build/bazel/platforms/arch:x86",
    "_x86_64_constraint": "//build/bazel/platforms/arch:x86_64",
    "_arm_constraint": "//build/bazel/platforms/arch:arm",
    "_arm64_constraint": "//build/bazel/platforms/arch:arm64",
    "_android_constraint": "//build/bazel/platforms/os:android",
    "_linux_constraint": "//build/bazel/platforms/os:linux",
    "_linux_musl_constraint": "//build/bazel/platforms/os:linux_musl",
    "_linux_bionic_constraint": "//build/bazel/platforms/os:linux_bionic",
    "_darwin_constraint": "//build/bazel/platforms/os:darwin",
}

_PlatformInfo = provider(
    "_PlatformInfo exports metadata about what platform the code is being run on.",
    fields = {
        "target" + name: "Whether the target platform has the constraint %s" % constraint
        for name, constraint in _name_to_constraint.items()
    },
)

def _platform_helper_impl(ctx):
    return [
        _PlatformInfo(**{
            "target" + name: ctx.target_platform_has_constraint(getattr(ctx.attr, name)[platform_common.ConstraintValueInfo])
            for name in _name_to_constraint
        }),
    ]

platform_helper = rule(
    implementation = _platform_helper_impl,
    attrs = {
        name: attr.label(default = Label(constraint))
        for name, constraint in _name_to_constraint.items()
    },
)

def _get_platform_info(helper):
    if _PlatformInfo not in helper:
        fail("Provided object was not an instance of platform_helper. " +
             "You should depend on //build/bazel/platforms:platform_helper and then pass " +
             "ctx.attr._platform_helper to this function.")
    return helper[_PlatformInfo]

def is_target_linux(helper):
    """Returns if the target platform is linux with any variation of libc."""
    platforminfo = _get_platform_info(helper)
    return (platforminfo.target_linux_constraint or
            platforminfo.target_linux_musl_constraint or
            platforminfo.target_linux_bionic_constraint)

def is_target_android(helper):
    """Returns if the target platform is android."""
    return _get_platform_info(helper).target_android_constraint

def is_target_darwin(helper):
    """Returns if the target platform is darwin."""
    return _get_platform_info(helper).target_darwin_constraint

def is_target_linux_or_android(helper):
    """Returns if the target platform is linux with any variation of libc, or android."""
    return is_target_linux(helper) or is_target_android(helper)

def is_target_x86(helper):
    """Returns if the target platform is 32-bit x86."""
    return _get_platform_info(helper).target_x86_constraint

def is_target_x86_64(helper):
    """Returns if the target platform is x86_64."""
    return _get_platform_info(helper).target_x86_64_constraint

def is_target_arm(helper):
    """Returns if the target platform is 32-bit arm."""
    return _get_platform_info(helper).target_arm_constraint

def is_target_arm64(helper):
    """Returns if the target platform is arm64."""
    return _get_platform_info(helper).target_arm64_constraint

def get_target_arch(helper):
    """Returns 'x86', 'x86_64', 'arm', or 'arm64' depending on the target platform."""
    platforminfo = _get_platform_info(helper)

    if platforminfo.target_x86_constraint:
        return "x86"
    elif platforminfo.target_x86_64_constraint:
        return "x86_64"
    elif platforminfo.target_arm_constraint:
        return "arm"
    elif platforminfo.target_arm64_constraint:
        return "arm64"

    fail("Unable to determine target arch")
