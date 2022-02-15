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

load(":library.bzl", "java_library")

def java_plugin(
        name,
        exports = None,
        **kwargs):
    """Bazel macro to export plugin static_libs dependencies
    """

    plugin_name = name + "_plugin"
    native.java_plugin(
        name = plugin_name,
        **kwargs,
    )

    java_library(
        name = name,
        exports = exports,
        exported_plugins = [":" + plugin_name]
    )
