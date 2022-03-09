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

# This bazel rule returns a data structure that encapsulates the
# contributions of a cc_library to an API surface

load(":cc_constants.bzl", "constants")

CcApiContributionInfo = provider(
  fields = {
    "name": "name of the cc library",
    "symbol_filepath": "path of map.txt describing the stable APIs of the library. Path is relative to workspace root",
    "headers_filepath": "path of header files presented by the library to external API domains. Path is relative to workspace root",
    "first_version": "the first Android version that contains this library",
  }
)

def _cc_api_contribution_impl(ctx):
  symbol_filepath = ctx.file.symbol_file.path
  headers_filepath = [header.path for header in ctx.files.headers]
  return [
    CcApiContributionInfo(
      name = ctx.label.name,
      symbol_filepath = symbol_filepath,
      headers_filepath = headers_filepath,
      first_version = ctx.attr.first_version,
    )
  ]

cc_api_contribution = rule(
  implementation = _cc_api_contribution_impl,
  attrs = {
    "symbol_file": attr.label(mandatory=True, allow_single_file=[".map.txt"]),
    "headers": attr.label_list(mandatory=True, allow_files=constants.hdr_dot_exts),
    "first_version": attr.string(mandatory=True),
  },
  provides = [CcApiContributionInfo],
)
