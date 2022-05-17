"""
Copyright (C) 2021 The Android Open Source Project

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

# A rule to generate files based on provided srcs and tools
def _gensrcs_impl(ctx):
    # The next two assignments can be created altogether by suing ctx.resolve_command
    # Because resolve_command is still in experimental, we can defer using it till later
    command = ctx.expand_location(ctx.attr.cmd).replace("$(IN)", "$1").replace("$(OUT)", "$2");
    tools = [
        tool[DefaultInfo].files_to_run
        for tool in ctx.attr.tools
    ]

    out_files = []
    for in_file in ctx.files.srcs:
        # an action for each pair of input and output file
        out_file = ctx.actions.declare_file(in_file.basename[:-len(in_file.extension)]+ ctx.attr.output_extension)
        ctx.actions.run_shell(
            tools = tools,
            outputs = [out_file],
            inputs = [in_file],
            arguments = [in_file.path, out_file.path],
            command = command
        )
        out_files.append(out_file)

    return [DefaultInfo(    
        files = depset(out_files),
    )]

gensrcs = rule(
    implementation = _gensrcs_impl,
    attrs = {
        "srcs": attr.label_list(allow_files = True),
        "output_extension": attr.string(mandatory = True),
        "cmd": attr.string(mandatory = True),
        "tools": attr.label_list(allow_files = True),
    },
)
