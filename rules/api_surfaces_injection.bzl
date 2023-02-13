"""
Copyright (C) 2023 The Android Open Source Project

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

def _impl(rctx):
    rctx.file("WORKSPACE", "")
    rctx.file("BUILD.bazel", "")
    build_dir = str(rctx.path(Label("//:BUILD")).dirname.dirname)
    api_surfaces_dir = build_dir + "/api_surfaces"
    api_surfaces = [
        "publicapi",
        "systemapi",
        "system-serverapi",
        "module-libapi",
        "testapi",
    ]  # TODO: Add CorePlatformApi, CoreApi, IntraCoreApi
    for api_surface in api_surfaces:
        # Create symlinks to out/api_surfaces in the external repository
        rctx.symlink(api_surfaces_dir + "/" + api_surface, api_surface)

api_surfaces_repository = repository_rule(
    implementation = _impl,
)
