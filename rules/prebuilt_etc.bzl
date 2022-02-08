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

load(":prebuilt_file.bzl", "PrebuiltFileInfo", "prebuilt_file")

# Info needed for prebuilt_etc modules
PrebuiltEtcInfo = PrebuiltFileInfo
_PrebuiltEtcInfo = provider(
    "Info needed for prebuilt_etc modules",
    fields = {
        "src": "Source file of this prebuilt",
        "sub_dir": "Optional subdirectory to install into",
        "filename": "Optional name for the installed file",
        "installable": "Whether this is directly installable into one of the partitions",
    },
)

def prebuilt_etc(
        name,
        src,
        sub_dir = None,
        filename = None,
        installable = True,
        # TODO(b/207489266): Fully support; data is currently simply dropped to prevent breakages.
        data = [],
        **kwargs):
    "Bazel macro to correspond with the prebuilt_etc Soong module."

    #dir = "/etc/"
    #if sub_dir:
    #    dir += sub_dir
    prebuilt_file(
        name = name,
        src = src,
        dir = "/etc/",  #dir,
        sub_dir = sub_dir,  # extra kwarg beyond prebuilt_file
        filename = filename,
        installable = installable,
        **kwargs
    )
