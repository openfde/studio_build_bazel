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

load("@bazel_skylib//lib:paths.bzl", "paths")

def _aidl_library_rule_impl(ctx):
    ext = ""
    if ctx.attr.lang == "java":
        ext = ".java"
    elif ctx.attr.lang == "cpp":
        ext = ".cpp"
    elif ctx.attr.lang == "rust":
        ext = ".rs"

    out_files = []
    for aidl_file in ctx.files.srcs:
        out_filename = paths.replace_extension(aidl_file.basename, ext)
        out_file = ctx.actions.declare_file(out_filename, sibling=aidl_file)
        out_files.append(out_file)

        args = ctx.actions.args()
        args.add_all(["-I " + i for i in ctx.attr.include_dirs])
        args.add(aidl_file.path)
        if ctx.attr.lang != "java":
            args.add_all(["--lang", ctx.label.lang])
            args.add_all(["--out", out_file.dirname])
        else:
            # why do I have to use this full path instead of the relative path?
            args.add(out_file)

        ctx.actions.run(
            inputs = [aidl_file] + ctx.files.imports,
            outputs = [out_file],
            arguments = [args],
            progress_message = "Generating %s AIDL binding from %s" % (ctx.attr.lang, aidl_file.short_path),
            executable = ctx.executable._aidl_tool,
        )

    return [DefaultInfo(files = depset(out_files))]

aidl_library = rule(
    implementation = _aidl_library_rule_impl,
    attrs = {
        "srcs": attr.label_list(
            allow_files = [".aidl"],
            mandatory = True,
        ),
        "imports": attr.label_list(
            allow_files = [".aidl"],
            mandatory = True,
        ),
        "include_dirs": attr.string_list(
            mandatory = False,
        ),
        "flags": attr.string_list(
            mandatory = False,
        ),
        "lang": attr.string(
            values = ["java", "cpp", "rust"],
            mandatory = True,
        ),
        "_aidl_tool": attr.label(
            allow_files = True,
            executable = True,
            cfg = "exec",
            default = Label("//prebuilts/build-tools:linux-x86/bin/aidl"),
        ),
    },
)
