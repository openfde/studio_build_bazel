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

load(":library.bzl", "java_library")

def _java_plugin(
        name,
        deps = [],
        jarjar_rules = None,
        processor_class = None,
        **kwargs):
    if jarjar_rules:
        jarjar_dep = name + "_jarjar"
        java_library(
            name = jarjar_dep,
            exports = deps,
            **kwargs
        )
        deps = [jarjar_dep]

    native.java_plugin(
        name = name,
        deps = deps,
        processor_class = processor_class,
        **kwargs
    )

java_plugin = _java_plugin
