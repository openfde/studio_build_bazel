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

PrebuiltFileInfo = provider(
    "Info needed for prebuilt_file modules",
    fields = {
        "src": "Source file of this prebuilt",
        "dir": "Directory into which to install",
        "filename": "Optional name for the installed file",
        "installable": "Whether this is directly installable into one of the partitions",
    },
)

def _is_iterable(obj):
    return hasattr(obj, "__iter__")

def norm_src_file(name, src):
    if _is_iterable(src):
        if len(src) == 1:
            src = src[0]
        else:
            fail("src for ", name, " was a list of len ", len(src), ":\n", src)
    #if isinstance(src, str) and len(src) == 0:
        #fail("src for ", name, " was empty!")

     # if not iterable, assume it's a select, thus opaque
     return src

def _prebuilt_file_rule_impl(ctx):
    print("@FILES: " + str(ctx.files))

    # if not iterable, assume it's a select, thus opaque
    src = ctx.files.src
    if _is_iterable(src):
        if len(src) == 1:
            src = src[0]
        else:
            fail("Expected src for ", ctx.label.name, ", if not a select, to be a list of length 1; it's instead ", len(src), ":\n", src)
    src = norm_src_file(ctx.label.name, src)

    return [
        PrebuiltFileInfo(
            src = src,
            dir = ctx.attr.dir,
            filename = ctx.attr.filename,
            installable = ctx.attr.installable,
        ),
    ]

_prebuilt_file = rule(
    implementation = _prebuilt_file_rule_impl,
    attrs = {
        "src": attr.label(
            mandatory = True,
            allow_files = True,
            # TODO(b/217908237): reenable allow_single_file
            # allow_single_file = True,
        ),
        "dir": attr.string(mandatory = True),
        "filename": attr.string(),
        "installable": attr.bool(default = True),
    },
)

def prebuilt_file(
        name,
        src,
        dir,
        filename = None,
        installable = True,
        # TODO(b/207489266): Fully support;
        # data is currently dropped to prevent breakages from e.g. prebuilt_etc
        data = [],
        **kwargs):
    "Bazel macro to correspond with the e.g. prebuilt_etc and prebuilt_usr_share Soong modules."

    print("\n@@@@name: " + str(name) +
          "\n@@@@src: " + str(src) +
          "\n@@@@dir: " + str(dir) +
          "\n@@@@filename: " + str(filename) +
          "\n")

    src = norm_src_file(name, src)
    if len(dir) == 0:
        fail("@@dir for ", name, " was empty!")

    _prebuilt_file(
        name = name,
        src = src,
        dir = dir,
        filename = filename,
        installable = installable,
        **kwargs
    )
