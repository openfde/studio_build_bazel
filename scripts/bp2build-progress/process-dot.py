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

"""A Python script to process bazel query dot files into a bp2build progress tracker."""

import argparse
import glob
import os
import shutil
import sys
import re
from bazel_tools.tools.python.runfiles import runfiles

def parse_module_name(line):
    name = line.strip()
    name = name.replace("\"", "")
    if ":" in name:
        name = name.split(":")[1]
    return name

def get_converted_modules():
    r = runfiles.Create()
    ret = []
    with open(r.Rlocation("__main__/build/bazel/scripts/bp2build-progress/converted.txt"), "r") as f:
        ret = [line.strip() for line in f.readlines()]
    return set(ret)

def remove_variants(line):
    p = re.compile(r"(--[^\"]+\")")
    # Remove variants from label
    if "--" in line:
        line = p.sub('"', line)
    return line

def remove_self_edges(line):
    if "->" in line:
        # Remove self-edges
        src, dst = line.split("->")
        if src.strip() == dst.strip():
            return ""
    return line

def color_converted_modules(line, converted_modules):
    if "->" in line:
        return line
    if '"' in line and parse_module_name(line) in converted_modules:
        # Color converted nodes
        line = line + " [color=black, style=filled, fillcolor=green]"
    return line

def main():
    parser = argparse.ArgumentParser(description="")
    parser.add_argument("dot_file", help = "path to the dot file")
    args = parser.parse_args()
    dot_file = args.dot_file

    converted_modules = get_converted_modules()
    with open(dot_file, "r") as f:
        seen = {}
        for line in f:
            line = line.rstrip()
            line = remove_variants(line)
            line = remove_self_edges(line)
            line = color_converted_modules(line, converted_modules)

            # Prevent duplicate edges due to variants
            if line not in seen:
                print(line)
                seen[line] = True

if __name__ == "__main__":
    main()
