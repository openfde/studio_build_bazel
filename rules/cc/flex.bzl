"""Build rule for converting `.l` or `.ll` to C or C++ sources with Flex.

This file is based on [flex.bzl](https://source.corp.google.com/piper///depot/google3/third_party/flex/flex.bzl;l=88)
from google3.

IMPORTANT: we _strongly recommend_ that you include a unique and project-
specific `%option prefix="myproject"` directive in your scanner spec to avoid
very hard-to-debug symbol name conflict problems if two scanners are linked
into the same dynamically-linked executable.  Consider using ANTLR for new
projects.

By default, flex includes the definition of a static function `yyunput` in its
output. If you never use the lex `unput` function in your lex rules, however,
`yyunput` will never be called. This causes problems building the output file,
as llvm issues warnings about static functions that are never called. To avoid
this problem, use `%option nounput` in the declarations section if your lex
rules never use `unput`.

Note that if you use the c++ mode of flex, you will need to include the
boilerplate header `FlexLexer.h` file in any `cc_library` which includes the
generated flex scanner directly.  This is typically done by
`#include <FlexLexer.h>` with a declared BUILD dependency on
`//third_party/flex:FlexLexer`.

Flex invokes m4 behind the scenes to generate the output scanner.  As such,
all genlex rules have an implicit dependency on `//third_party/m4:m4`.  Note
also that certain M4 control sequences (notably exactly the strings `"[["` and
`"]]"`) are not correctly handled by flex as a result.

This supports `.l`, `.ll`, `.lex`, and `.lpp` files. `.l` and `.lex` files can
be included in the same target together, as can `.ll` and `.lpp` files, but
these two groups cannot be mixed. If both are needed, create two separate
targets

Examples
--------

This is a simple example.
```
genlex(
    name = "html_lex_lex",
    src = "html.lex",
)
```

This example uses a `.tab.hh` file.
```
genlex(
    name = "rules_l",
    src = "rules.lex",
    includes = [
        "rules.tab.hh",
    ],
)
```
"""

def _genlex_impl(ctx):
    """Implementation for genlex rule."""

    exts = [f.basename.partition(".")[-1] for f in ctx.files.srcs]
    contains_l = False
    contains_ll = False
    for ext in exts:
        if ext in ["l", "lex"]:
            contains_l = True
        if ext in ["ll", "lpp"]:
            contains_ll = True
    if contains_l and contains_ll:
        fail(
            "srcs contains both .l and .ll files. Please use separate targets."
        )
    outputs = []
    for src_file in ctx.files.srcs:
        args = ctx.actions.args()
        output_filename = ""

        src_ext = src_file.extension
        split_filename = src_file.basename.partition(".")
        filename_without_ext = split_filename[0]

        if src_ext in ["l", "lex"]:
            output_filename = filename_without_ext + ".c"
        elif src_ext in ["ll", "lpp"]:
            output_filename = filename_without_ext + ".cc"
        output_file = ctx.actions.declare_file(output_filename)
        outputs += [output_file]
        args.add("-o", output_file.path)

        if ctx.attr.prefix:
            prefix = ctx.attr.prefix
        else:
            prefix = filename_without_ext
        args.add("-P", prefix)

        args.add_all(ctx.attr.lexopts)
        args.add(src_file)

        ctx.actions.run(
            executable = ctx.executable._flex,
            env = {
                "M4": ctx.executable._m4.path,
            },
            arguments = [args],
            inputs = [src_file] + ctx.files.includes,
            tools = [ctx.executable._m4],
            outputs = [output_file],
            mnemonic = "Flex",
            progress_message = "Generating %s from %s" % (
                output_filename,
                src_file.short_path,
            ),
        )
        return [DefaultInfo(files = depset(outputs))]

genlex = rule(
    implementation = _genlex_impl,
    doc = "Generate C/C++-language sources from a lex file using Flex.",
    attrs = {
        "srcs": attr.label_list(
            mandatory = True,
            allow_files = [".l", ".ll", ".lex", ".lpp"],
            doc = "The lex source file for this rule",
        ),
        "includes": attr.label_list(
            allow_files = True,
            doc = "A list of headers that are included by the .lex file",
        ),
        "prefix": attr.string(
            doc = "External symbol prefix for Flex. This string is " +
                  "passed to flex as the -P option, causing the resulting C " +
                  "file to define external functions named 'prefix'text, " +
                  "'prefix'in, etc.  The default is the basename of the " +
                  "source file without the .lex extension.",
        ),
        "lexopts": attr.string_list(
            doc = "A list of options to be added to the flex command line.",
        ),
        "_flex": attr.label(
            default = "//prebuilts/build-tools:flex",
            executable = True,
            cfg = "host",
        ),
        "_m4": attr.label(
            default = "//prebuilts/build-tools:m4",
            executable = True,
            cfg = "host",
        ),
    },
    output_to_genfiles = True,
)
