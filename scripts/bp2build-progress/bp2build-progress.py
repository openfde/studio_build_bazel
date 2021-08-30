#!/usr/bin/env python3
#
# Copyright (C) 2021 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#   http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

"""A json-module-graph postprocessing script to generate a bp2build progress tracker."""

import argparse
import glob
import os
import shutil
import sys
import re
import collections
import json
from bazel_tools.tools.python.runfiles import runfiles

# This list of module types are omitted from the report and graph
# for brevity and simplicity. Presence in this list doesn't mean
# that they shouldn't be converted, but that they are not that useful
# to be recorded in the graph or report currently.
IGNORED_KINDS = set([
    "license_kind",
    "license",

    "cc_defaults",
    "cc_prebuilt_object",
    "cc_prebuilt_library_headers",
    "cc_prebuilt_library_shared",
    "cc_prebuilt_library_static",
    "cc_prebuilt_library_static",
    "cc_prebuilt_library",

    "ndk_prebuilt_static_stl",
    "ndk_library",
])

def get_converted_modules():
    r = runfiles.Create()
    ret = []
    with open(r.Rlocation("__main__/build/bazel/scripts/bp2build-progress/converted.txt"), "r") as f:
        ret = [line.strip() for line in f.readlines()]
    return set(ret)

def get_os_variation(module):
    dep_variations = module.get("Variations")
    dep_variation_os = ""
    if dep_variations != None:
        dep_variation_os = dep_variations.get("os")
    return dep_variation_os

def generate_dot_file(modules, converted, name_to_kind, title):
    DOT_TEMPLATE = """
digraph mygraph {{
  node [shape=box];

  %s
}}
"""

    make_node = lambda module, color: \
        '"%s\\n%s" [color=black, style=filled, fillcolor=%s]' % (module, name_to_kind.get(module), color)
    make_edge = lambda module, dep: \
        '"%s\\n%s" -> "%s\\n%s"' % (module, name_to_kind.get(module), dep, name_to_kind.get(dep))

    # Check that all modules in the argument are in the list of converted modules
    all_converted = lambda modules: all(map(lambda m: m in converted), modules)

    dot_entries = []

    for module, deps in modules.items():
        if module in converted:
            # Skip converted modules (nodes)
            continue
        elif module not in converted:
            if all_converted(deps):
                dot_entries.append(make_node(module, 'yellow'))
            else:
                dot_entries.append(make_node(module, 'tomato'))


        # Print all edges for this module
        for dep in list(deps):
            # Skip converted deps (edges)
            if dep not in converted:
                dot_entries.append(make_edge(module, dep))

    print(DOT_TEMPLATE % "\n  ".join(dot_entries))


# Generate a report for each module in the transitive closure, and the blockers for each module
def generate_report(modules, converted, name_to_kind, title):
    report_lines = []

    report_lines.append("bp2build report: %s" % title)

    report_lines.append("Ignored module types: %s" % IGNORED_KINDS)

    report_lines.append("Transitive dependency closure:")

    blocked_modules_report = dict()

    for module, deps in modules.items():
        unconverted_deps = list(filter(lambda dep: dep not in converted, list(deps)))
        unconverted_count = len(unconverted_deps)
        if module not in converted:
            report_entry = "%s [%s]: %s" % (module, name_to_kind.get(module), ", ".join(unconverted_deps))
            blocked_modules_report.setdefault(unconverted_count, []).append(report_entry)

    for count, modules in reversed(sorted(blocked_modules_report.items())):
        report_lines.append("\n%d unconverted deps remaining:" % count)
        for module_string in modules:
            report_lines.append("  " + module_string)

    print("\n".join(report_lines))

def main():
    parser = argparse.ArgumentParser(description="")
    parser.add_argument("mode", help = "mode: graph or report")
    parser.add_argument("title", help = "title of graph/report")
    parser.add_argument("json_file", help = "path to the processed module json file")
    args = parser.parse_args()

    mode = args.mode
    title = args.title
    json_file = args.json_file

    converted = set(get_converted_modules())

    ignored = set()
    name_to_kind = dict()
    modules = dict()

    with open(json_file, "r") as f:
        full_transitive_deps = json.load(f)
        # Do a single pass to find all top-level modules to be ignored
        for module in full_transitive_deps:
            if module["Type"] in IGNORED_KINDS:
                ignored.add(module["Name"])

            name_to_kind.setdefault(module["Name"], module["Type"])

        for module in full_transitive_deps:
            module_name = module["Name"]
            if module_name not in ignored:
                if get_os_variation(module) == "windows":
                    # ignore the windows variations of modules
                    continue
                modules.setdefault(module_name, set())
                for dep in module["Deps"]:
                    dep_name = dep["Name"]
                    if dep_name not in ignored and dep_name != module_name:
                        modules.get(module_name).add(dep_name)

    if mode == "graph":
        generate_dot_file(modules, converted, name_to_kind, title)
    elif mode == "report":
        generate_report(modules, converted, name_to_kind, title)
    else:
        raise RuntimeError("unknown mode: %s" % mode)

if __name__ == "__main__":
    main()
