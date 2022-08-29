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

"""Bazel rules for exporting API contributions of CC libraries"""

load("@bazel_skylib//lib:paths.bzl", "paths")
load("//build/bazel/rules/cc:cc_constants.bzl", "constants")
load("//build/bazel/rules/cc:cc_library_headers.bzl", "cc_library_headers")

"""A Bazel provider that encapsulates the headers presented to an API surface"""
CcApiHeaderInfo = provider(
    fields = {
        "name": "Name identifying the header files",
        "root": "Directory containing the header files, relative to workspace root. This will become the -I parameter in consuming API domains. This defaults to the current Bazel package",
        "headers": "The header (.h) files presented by the library to an API surface",
        "system": "bool, This will determine whether the include path will be -I or -isystem",
        "arch": "Target arch of devices that use these header files to compile. The default is empty, which means that it is arch-agnostic",
    },
)

def _cc_api_header_impl(ctx):
    """Implementation for the cc_api_headers rule.
    This rule does not have any build actions, but returns a `CcApiHeaderInfo` provider object"""
    headers_filepath = [header.path for header in ctx.files.hdrs]
    root = paths.dirname(ctx.build_file_path)
    if ctx.attr.include_dir:
        root = paths.join(root, ctx.attr.include_dir)
    info = CcApiHeaderInfo(
        name = ctx.label.name,
        root = root,
        headers = headers_filepath,
        system = ctx.attr.system,
        arch = ctx.attr.arch,
    )
    return [
        info,
        CcApiHeaderInfoList(
            headers_list = [info],
        ),
    ]

"""A bazel rule that encapsulates the header contributions of a CC library to an API surface
This rule does not contain the API symbolfile (.map.txt). The API symbolfile is part of the cc_api_contribution rule
This layering is necessary since the symbols present in a single .map.txt file can be defined in different include directories
e.g.
├── Android.bp
├── BUILD
├── include <-- cc_api_headers
├── include_other <-- cc_api_headers
├── libfoo.map.txt
"""
_cc_api_headers = rule(
    implementation = _cc_api_header_impl,
    attrs = {
        "include_dir": attr.string(
            mandatory = False,
            doc = "Directory containing the header files, relative to the Bazel package. This relative path will be joined with the Bazel package path to become the -I parameter in the consuming API domain",
        ),
        "hdrs": attr.label_list(
            mandatory = True,
            allow_files = constants.hdr_dot_exts,
            doc = "List of .h files presented to the API surface. Glob patterns are allowed",
        ),
        "system": attr.bool(
            default = False,
            doc = "Boolean to indicate whether these are system headers",
        ),
        "arch": attr.string(
            mandatory = False,
            values = ["arm", "arm64", "x86", "x86_64"],
            doc = "Arch of the target device. The default is empty, which means that the headers are arch-agnostic",
        ),
    },
)

"""Used in api_header macros to prevent name collision with the base cc_header module"""

def api_target_name(name):
    return name + "_api"

def cc_api_headers(
        name,
        include_dir = "",
        hdrs = [],
        system = False,
        arch = None,
        **kwargs):
    if not include_dir:
        include_select = []
    elif not arch:
        include_select = [include_dir]
    else:
        include_select = select({
            "//build/bazel/platforms/arch:%s" % (arch): [include_dir],
            "//conditions:default": [],
        })

    cc_library_headers(
        name = name,
        hdrs = [],  # TODO(b/186116353): Header inputs to cc_library_headers are not fully specified currently
        export_includes = include_select if not system else [],
        export_system_includes = include_select if system else [],
        **kwargs
    )

    _cc_api_headers(
        name = api_target_name(name),
        include_dir = include_dir,
        hdrs = hdrs,
        system = system,
        arch = arch,
        **kwargs
    )

"""List container for multiple CcApiHeaderInfo providers"""
CcApiHeaderInfoList = provider(
    fields = {
        "headers_list": "List of CcApiHeaderInfo providers presented by a target",
    },
)

def _cc_api_library_headers_impl(ctx):
    hdrs_list = [dep[CcApiHeaderInfo] for dep in ctx.attr.hdrs]
    return [
        CcApiHeaderInfoList(
            headers_list = hdrs_list,
        ),
    ]

_cc_api_library_headers = rule(
    implementation = _cc_api_library_headers_impl,
    attrs = {
        "hdrs": attr.label_list(
            mandatory = True,
            providers = [CcApiHeaderInfo],
        ),
    },
)

def cc_api_library_headers(
        name,
        hdrs = [],
        export_includes = [],
        export_system_includes = [],
        arch = None,
        export_header_libs = [],
        **kwargs):
    cc_library_headers(
        name = name,
        hdrs = [],  # TODO(b/186116353): Header inputs to cc_library_headers are not fully specified currently
        export_includes = export_includes if not arch else select({
            "//build/bazel/platforms/arch:%s" % (arch): export_includes,
            "//conditions:default": [],
        }),
        export_system_includes = export_system_includes if not arch else select({
            "//build/bazel/platforms/arch:%s" % (arch): export_system_includes,
            "//conditions:default": [],
        }),
        **kwargs
    )

    header_deps = []
    for include in export_includes:
        _name = name + "_" + include
        cc_api_headers(
            name = _name,
            include_dir = include,
            hdrs = native.glob([paths.join(include, "**/*.h")]),
            system = False,
            arch = arch,
        )
        header_deps.append(api_target_name(_name))

    for system_include in export_system_includes:
        _name = name + "_" + system_include
        cc_api_headers(
            name = _name,
            include_dir = system_include,
            hdrs = native.glob([paths.join(system_include, "**/*.h")]),
            system = True,
            arch = arch,
        )
        header_deps.append(api_target_name(_name))

    for header_lib in export_header_libs:
        header_deps.append(api_target_name(header_lib))

    _cc_api_library_headers(
        name = api_target_name(name),
        hdrs = header_deps,
        **kwargs
    )

"""A Bazel provider that encapsulates the contributions of a CC library to an API surface"""
CcApiContributionInfo = provider(
    fields = {
        "name": "Name of the cc library",
        "api": "Path of map.txt describing the stable APIs of the library. Path is relative to workspace root",
        "headers": "metadata of the header files of the cc library",
    },
)

def _cc_api_contribution_impl(ctx):
    """Implemenation for the cc_api_contribution rule
    This rule does not have any build actions, but returns a `CcApiContributionInfo` provider object"""
    api_filepath = ctx.file.api.path
    headers = [h[CcApiHeaderInfo] for headers_list in ctx.attr.hdrs for h in headers_list[CcApiHeaderInfoList]]
    name = ctx.attr.library_name or ctx.label.name
    return [
        CcApiContributionInfo(
            name = name,
            api = api_filepath,
            headers = headers,
        ),
    ]

_cc_api_contribution = rule(
    implementation = _cc_api_contribution_impl,
    attrs = {
        "library_name": attr.string(
            mandatory = False,
            doc = "Name of the library. This can be different from `name` to prevent name collision with the implementation of the library in the same Bazel package. Defaults to label.name",
        ),
        "api": attr.label(
            mandatory = True,
            allow_single_file = [".map.txt"],
            doc = ".map.txt file of the library",
        ),
        "hdrs": attr.label_list(
            mandatory = False,
            providers = [CcApiHeaderInfoList],
            doc = "Header contributions of the cc library. This should return a `CcApiHeaderInfo` provider",
        ),
    },
)

def cc_api_contribution(
        name,
        library_name = "",
        api = None,
        hdrs = [],
        **kwargs):
    _cc_api_contribution(
        name = name,
        library_name = library_name,
        api = api,
        hdrs = [api_target_name(hdr) for hdr in hdrs],
        **kwargs
    )
