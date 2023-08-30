# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

"""droiddoc_exported_dir soong module equivalent"""

def _droiddoc_exported_dir_rule_impl(ctx):
    return [
        DefaultInfo(
            files = depset(ctx.files.srcs),
            dir = "{}/{}".format(ctx.package, ctx.attr.dir) if ctx.attr.dir else ctx.package,
        ),
    ]

_droiddoc_exported_dir = rule(
    implementation = _droiddoc_exported_dir_rule_impl,
    attrs = {
        "dir": attr.string(),
        "srcs": attr.label_list(allow_empty = False, allow_files = True, mandatory = True),
    },
)

def droiddoc_exported_dir(name, dir, srcs, **kwargs):
    _droiddoc_exported_dir(
        name = name,
        dir = dir,
        srcs = srcs,  #
        **kwargs
    )
