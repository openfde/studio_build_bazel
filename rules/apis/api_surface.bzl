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

"""TODO(spandandas): Write module docstring."""

load(":cc_api_contribution.bzl", "CcApiContributionInfo")

# TODO: Add java, hidl, tools etc
# TODO: Simple check for asserting api_domain is in [system,vendor,...]?
def _api_surface_impl(ctx):
  cc_libraries = [cc_library[CcApiContributionInfo] for cc_library in ctx.attr.cc_libraries]
  api_surface = struct(
    name = ctx.attr.surface_name,
    version = ctx.attr.version,
    api_domain = ctx.attr.api_domain,
    cc_libraries = cc_libraries,
  )

  contrib_metadata_filestem = "-".join([ctx.attr.surface_name,
                                        ctx.attr.api_domain,
                                        str(ctx.attr.version),])
  out = ctx.actions.declare_file(contrib_metadata_filestem + ".json")
  ctx.actions.write(out, json.encode(api_surface))
  return [DefaultInfo(files=depset([out]))]

api_surface = rule(
  implementation = _api_surface_impl,
  attrs = {
    "surface_name": attr.string(mandatory=True, doc="Name of the API surface"),
    "version": attr.int(mandatory=True, doc="Version of the API surface."),
    "api_domain": attr.string(mandatory=True, doc="The API domain that is contributing to the API surface. The (surface_name,api_domain,version) triple should be unique"),
    "cc_libraries": attr.label_list(providers=[CcApiContributionInfo]),
  }
)

