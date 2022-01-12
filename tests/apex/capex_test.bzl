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

def capex_test(name, apex, **kwargs):
    """This verifies:
       1) the apex is compressed to generate .capex file
       2) the .capex file contains file "original_apex".
    """

    native.sh_library(
        name = name + "_wrapper_sh_lib",
        data = [apex],
    )
    native.sh_test(
        name = name,
        srcs = ["capex_test.sh"],
        deps = ["@bazel_tools//tools/bash/runfiles"],
        data = [
            ":" + name + "_wrapper_sh_lib",
            "@bazel_tools//tools/zip:zipper",
            apex,
        ],
        args = ["$(location " + apex + ")"],
    )
