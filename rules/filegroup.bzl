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

load("//build/bazel/rules/cc:cc_constants.bzl", "constants")
load("@bazel_skylib//lib:paths.bzl", "paths")

def extension(f):
    return f.split(".")[-1]

def group_files_by_ext(files):
    cpp = []
    c = []
    asm = []

    # This for-loop iterator works because filegroups in Android don't use
    # configurable selects.
    for f in files:
        if extension(f) in constants.c_src_exts:
            c += [f]
        elif extension(f) in constants.cpp_src_exts:
            cpp += [f]
        elif extension(f) in constants.as_src_exts:
            asm += [f]
        else:
            # not C based
            continue
    return cpp, c, asm

def _strip_path_prefix(path, prefix):
    if not prefix or prefix == ".":
        return path
    if not path.startswith(prefix) or not path[len(prefix):].startswith('/'):
        fail("Expected prefix %s for path %s" % (prefix, path))
    return path[len(prefix):].lstrip("/")

def _strip_prefix_from_files_impl(ctx):
    strip_prefix = paths.normalize(ctx.attr.strip_prefix)

    input_files = []
    output_files = []
    for src in ctx.attr.srcs:
        for f in src[DefaultInfo].files.to_list():
            input_files.append(f)
            out = _strip_path_prefix(_strip_path_prefix(f.path, ctx.label.package), strip_prefix)
            output_files.append(ctx.actions.declare_file(out))

    ctx.actions.run_shell(
        command = "cp -r --reflink=auto $1 $2",
        arguments = [
            paths.join(ctx.label.package, strip_prefix) + "/*",
            paths.join(ctx.bin_dir.path, ctx.label.package),
        ],
        inputs = input_files,
        outputs = output_files,
    )

    return [DefaultInfo(files = depset(output_files))]

_strip_prefix_from_files = rule(
    implementation = _strip_prefix_from_files_impl,
    attrs = {
        "srcs": attr.label_list(allow_files = True),
        "strip_prefix": attr.string(),
    },
)

# _filegroup is equivalent to native.filegroup except it also supports
# a path argument that copies files in the path to the current directory
# before calling native.filegroup
def _filegroup(name, srcs = [], strip_prefix = None, **kwargs):
    if not strip_prefix:
        native.filegroup(
            name = name,
            srcs = srcs,
            **kwargs
        )
        return

    _strip_prefix_from_files(
        name = name + "_moved_srcs",
        srcs = srcs,
        strip_prefix = strip_prefix,
    )

    native.filegroup(
        name = name,
        srcs = [":" + name + "_moved_srcs"],
        **kwargs
    )

# Filegroup is a macro because it needs to expand to language specific source
# files for cc_library's srcs_as, srcs_c and srcs attributes.
def filegroup(name, srcs = [], path = None, **kwargs):
    _filegroup(
        name = name,
        srcs = srcs,
        path = path,
        **kwargs
    )

    # These genrule prevent empty filegroups being used as deps to cc libraries,
    # avoiding the error:
    #
    # in srcs attribute of cc_library rule //foo/bar:baz:
    # '//foo/bar/some_other:baz2' does not produce any cc_library srcs files.
    null_file_prefix = paths.join(path if path else "", name)
    native.genrule(
        name = name + "_null_cc",
        outs = [null_file_prefix + "_null.cc"],
        cmd = "touch $@",
    )
    native.genrule(
        name = name + "_null_c",
        outs = [null_file_prefix + "_null.c"],
        cmd = "touch $@",
    )
    native.genrule(
        name = name + "_null_s",
        outs = [null_file_prefix + "_null.S"],
        cmd = "touch $@",
    )

    cpp_srcs, c_srcs, as_srcs = group_files_by_ext(srcs)
    _filegroup(
        name = name + "_cpp_srcs",
        srcs = [null_file_prefix + "_null.cc"] + cpp_srcs,
        path = path,
    )
    _filegroup(
        name = name + "_c_srcs",
        srcs = [null_file_prefix + "_null.c"] + c_srcs,
        path = path,
    )
    _filegroup(
        name = name + "_as_srcs",
        srcs = [null_file_prefix + "_null.S"] + as_srcs,
        path = path,
    )
