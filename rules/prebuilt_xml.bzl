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
load(":prebuilt_file.bzl", "PrebuiltFileInfo")

_handled_dir = ["etc"]

def _prebuilt_xml_impl(ctx):
    schema = ctx.files.schema
    srcs = ctx.files.src

    if len(srcs) != 1:
        fail("src for %s is expected to be singular, but is of len %s\n", ctx.label.name, len(srcs))

    if len(schema) > 1:
        fail("expected at most one schema but got %s \n", len(schema))

    args = ctx.actions.args()
    inputs = [srcs[0]]

    if len(schema) != 0:
        if schema[0].extension == "dtd":
            args.add("--dtdvalid", schema[0].path)
        elif schema[0].extension == "xsd":
            args.add("--schema", schema[0].path)
        inputs.append(schema[0])

    args.add(srcs[0])
    args.add(">")
    args.add("/dev/null")
    args.add("&&")
    args.add("touch")
    args.add("-a")
    args.add(srcs[0].basename + "-timestamp")

    validation_output = ctx.actions.declare_file(ctx.attr.name + ".validation")
    args.add(validation_output.path)

    ctx.actions.run(
        outputs = [validation_output],
        inputs = inputs,
        executable = ctx.executable._xml_validation_tool,
        arguments = [args],
    )

    filename = ""

    if ctx.attr.filename_from_src and ctx.attr.filename != "":
        fail("filename is set. filename_from_src cannot be true")
    elif ctx.attr.filename != "":
        filename = ctx.attr.filename
    elif ctx.attr.filename_from_src:
        filename = srcs[0]
    else:
        filename = ctx.attrs.name

    return [
        PrebuiltFileInfo(
            src = srcs[0],
            dir = "etc/xml",
            filename = filename,
        ),
        DefaultInfo(files = depset(srcs)),
        OutputGroupInfo(_validation = depset([validation_output])),
    ]

prebuilt_xml = rule(
    doc = """
    prebuilt_etc_xml installs an xml file under <partition>/etc/<subdir>.
    It also optionally validates the xml file against the schema.
    """,
    implementation = _prebuilt_xml_impl,
    attrs = {
        "src": attr.label(
            mandatory = True,
            allow_files = True,
        ),
        "schema": attr.label(
            allow_single_file = [".dtd", ".xsd"],
            doc = "Optional DTD or XSD that will be used to validate the xml file",
        ),
        "filename": attr.string(),
        "filename_from_src": attr.bool(),
        "_xml_validation_tool": attr.label(
            default = "//external/libxml2:xmllint",
            executable = True,
            cfg = "exec",
        ),
    },
)
