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

load("//build/bazel/rules/cc:cc_constants.bzl", "constants")

CcApiHeaderInfo = provider(
  fields = {
    "name": "name of the cc header target",
    "root": "directory containing the header files from the root of the workspace. This will become the -I parameter in consuming API domains",
    "headers": "header files presented by the library to external API domains",
  }
)

#TODO: Add documentation why a separate rule is necessary for header contributions
def _cc_api_header_impl(ctx):
  headers_filepath = [header.path for header in ctx.files.hdrs]
  return [
    CcApiHeaderInfo(
      name = ctx.label.name,
      root = ctx.attr.root,
      headers = headers_filepath,
    )
  ]

cc_api_headers = rule(
  implementation = _cc_api_header_impl,
  attrs = {
    "root": attr.string(mandatory=True),
    "hdrs": attr.label_list(mandatory=True, allow_files=constants.hdr_dot_exts),
  }
)

CcApiContributionInfo = provider(
  fields = {
    "name": "name of the cc library",
    "api": "path of map.txt describing the stable APIs of the library. Path is relative to workspace root",
    "headers": "header files and header root provided by this library",
  }
)

def _cc_api_contribution_impl(ctx):
  api_filepath= ctx.file.api.path
  headers = [header[CcApiHeaderInfo] for header in ctx.attr.hdrs]
  return [
    CcApiContributionInfo(
      name = ctx.label.name,
      api = api_filepath,
      headers = headers,
    )
  ]

cc_api_contribution = rule(
  implementation = _cc_api_contribution_impl,
  attrs = {
    "api": attr.label(mandatory=True, allow_single_file=[".map.txt"]),
    "hdrs": attr.label_list(mandatory=True, providers=[CcApiHeaderInfo]),
  }
)
