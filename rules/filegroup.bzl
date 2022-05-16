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

def _filegroup(name, srcs = [], path = None, **kwargs):
    if path:
        moved_srcs = []
        for src in srcs:
            if not src.startswith(path):
                fail("All srcs to a filegroup must start with the value of the path attribute, path: %s, src: %s" % (path, src))
            moved_srcs.append(src[len(path):].lstrip('/'))

        native.genrule(
            name = name + "_moved_srcs",
            srcs = srcs,
            outs = moved_srcs,
            tools = ["//build/bazel/rules:copy_many_files"],
            cmd = "$(location //build/bazel/rules:copy_many_files) $(SRCS) -- $(OUTS)",
        )
        native.filegroup(
            name = name,
            srcs = [":" + name + "_moved_srcs"],
            **kwargs
        )
    else:
        native.filegroup(
            name = name,
            srcs = srcs,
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
    path_prefix = path if path else ""
    if path_prefix and not path_prefix.endswith('/'):
        path_prefix += '/'
    native.genrule(
        name = name + "_null_cc",
        outs = [path_prefix + name + "_null.cc"],
        cmd = "touch $@",
    )
    native.genrule(
        name = name + "_null_c",
        outs = [path_prefix + name + "_null.c"],
        cmd = "touch $@",
    )
    native.genrule(
        name = name + "_null_s",
        outs = [path_prefix + name + "_null.S"],
        cmd = "touch $@",
    )

    cpp_srcs, c_srcs, as_srcs = group_files_by_ext(srcs)
    _filegroup(
        name = name + "_cpp_srcs",
        srcs = [path_prefix + name + "_null.cc"] + cpp_srcs,
        path = path,
    )
    _filegroup(
        name = name + "_c_srcs",
        srcs = [path_prefix + name + "_null.c"] + c_srcs,
        path = path,
    )
    _filegroup(
        name = name + "_as_srcs",
        srcs = [path_prefix + name + "_null.S"] + as_srcs,
        path = path,
    )
