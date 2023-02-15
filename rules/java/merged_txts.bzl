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

load("//build/bazel/rules/java:sdk_library.bzl", "JavaSdkLibraryInfo")

def _get_inputs(ctx):
    inputs = []

    # get input from base
    # from_base = []
    # print(ctx.attr.base)

    from_deps = []
    if ctx.attr.scope == "public":
        from_deps = [d[JavaSdkLibraryInfo].public for d in ctx.attr.deps]
    elif ctx.attr.scope == "system":
        from_deps = [d[JavaSdkLibraryInfo].system for d in ctx.attr.deps]
    elif ctx.attr.scope == "module-lib":
        from_deps = [d[JavaSdkLibraryInfo].module_lib.path for d in ctx.attr.deps]
    elif ctx.attr.scope == "system-server":
        from_deps = [d[JavaSdkLibraryInfo].system_lib for d in ctx.attr.deps]

    # return depset(inputs)
    return depset(from_deps)

def _merged_txts_impl(ctx):
    outputs = ctx.actions.declare_file(ctx.attr.name)
    inputs = _get_inputs(ctx)
    args = ctx.actions.args()
    args.add_all(inputs)
    args.add("--api", outputs)
    ctx.actions.run(
        outputs = [outputs],
        inputs = inputs,
        executable = ctx.executable._metalava,
        arguments = [args],
    )
    return [DefaultInfo(files = depset([outputs]))]

merged_txts = rule(
    implementation = _merged_txts_impl,
    attrs = {
        "scope": attr.string(
            doc = "api scope",
        ),
        "base": attr.label(
            allow_rules = ["filegroup"],
            doc = "for checked in base current.txt",
        ),
        "deps": attr.label_list(
            providers = [JavaSdkLibraryInfo],
        ),
        "_metalava": attr.label(
            default = "//tools/metalava:metalava",
            executable = True,
            cfg = "exec",
        ),
    },
)
