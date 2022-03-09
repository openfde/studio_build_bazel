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

# This bazel rule generates a json file with the location of the api surface
# contribution files in the source tree.

# The json file will be used by the multi-tree build orchestrator to
# 1. Copy contribution files to multi-tree out/
# 2. Generate Android.bp files

load(":cc_api_contribution.bzl", "CcApiContributionInfo")

def _cc_api_surface_impl(ctx):
  contributions = [contribution[CcApiContributionInfo] for contribution in ctx.attr.contributions]
  api_surface = struct(
    name = ctx.label.name,
    contributions = contributions,
  )
  out = ctx.actions.declare_file(ctx.label.name + ".json")
  ctx.actions.write(out, json.encode(api_surface))
  return [DefaultInfo(files=depset([out]))]

cc_api_surface = rule(
  implementation = _cc_api_surface_impl,
  attrs = {
    "contributions": attr.label_list(mandatory=True, providers=[CcApiContributionInfo]),
  }
)
