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

load(":jarjar.bzl", "jarjar_transform")

def java_library(
    name = "",
    javacopts = [],
    jarjar_rules = None,
    **kwargs):
    # Disable the error prone check of HashtableContains by default. See https://errorprone.info/bugpattern/HashtableContains
    # HashtableContains error is reported when compiling //external/bouncycastle:bouncycastle-bcpkix-unbundled
    opts = ["-Xep:HashtableContains:OFF"] + javacopts

    library_name = name

    if jarjar_rules:
        library_name = name + "_java_library"
        jarjar_transform(
            name = name,
            rulefile = jarjar_rules,
            jars = ":" + library_name,
        )

    native.java_library(library_name, javacopts = opts, **kwargs)
