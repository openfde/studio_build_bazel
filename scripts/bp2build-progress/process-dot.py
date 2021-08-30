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
import collections
from bazel_tools.tools.python.runfiles import runfiles

def get_converted_modules():
    r = runfiles.Create()
    ret = []
    with open(r.Rlocation("__main__/build/bazel/scripts/bp2build-progress/converted.txt"), "r") as f:
        ret = [line.strip() for line in f.readlines()]
    return set(ret)

class Target(object):

    def __init__(self, package, label, is_converted):
        self._package = package
        self._label = label
        self._is_converted = is_converted
        self._ready_to_convert = False
        self._fillcolor = None

    def get_label(self):
        return self._label

    def get_full_label(self):
        return ":".join([self._package, self._label])

    def get_dot_attrs(self):
        if self._is_converted:
            fillcolor = 'green'
        elif self._ready_to_convert:
            fillcolor = 'yellow'
        else:
            return '' # no attrs

        return '[color=black, style=filled, fillcolor={}]'.format(fillcolor)

    def is_converted(self):
        return self._is_converted

    def set_ready_to_convert(self, ready_to_convert):
        self._ready_to_convert = ready_to_convert

    def get_ready_to_convert(self):
        return self._ready_to_convert

    def __repr__(self):
        return '"{}" {}'.format(self.get_full_label(), self.get_dot_attrs())

    def __hash__(self):
        return hash(self.get_full_label())

    def __eq__(self, other):
        if other == None:
            return False
        return self.get_full_label() == other.get_full_label()

class Bp2BuildGraph(object):

    def __init__(self, dot, converted_modules):
        self._graph = collections.defaultdict(set)
        self._converted_modules = converted_modules
        self._initialize_dot(dot)

    def _initialize_dot(self, dot):
        for line in dot:
            if "//" not in line:
                continue

            nodes = list(map(self._make_target, line.split("->")))
            if len(nodes) == 1:
                src = nodes[0]
                dst = None
            elif len(nodes) == 2:
                src = nodes[0]
                dst = nodes[1]

            self._graph[src].add(dst)

        self._set_ready_to_convert()

    def _make_target(self, full_label):
        full_label = full_label.strip().replace('"', '')
        full_label = full_label.partition("--")[0] # Remove variants from label
        package, label = full_label.split(":")
        return Target(package, label, self._is_converted(label))

    def _is_converted(self, label):
        return label in self._converted_modules

    def _set_ready_to_convert(self):
        for src, dsts in self._graph.items():
            if all(map(lambda dst: True if dst == None else self._is_converted(dst.get_label()), dsts)):
                src.set_ready_to_convert(True)

    def _dot_entry(self, src, dst):
        if dst == None:
            # Node entry
            return repr(src)
        else:
            return '"{}" -> "{}"'.format(src.get_full_label(), dst.get_full_label())

    def __repr__(self):
        entries = []
        for src, dsts in self._graph.items():
            for dst in dsts:
                entries += [self._dot_entry(src, dst)]

        ready_to_convert = list(map(lambda k: k.get_full_label(),
                                    filter(lambda k: k.get_ready_to_convert() and not k.is_converted(), self._graph.keys())))

        return """
digraph mygraph {{
  node [shape=box];
  {}

  /*
   Ready for conversion:
  {}
  */
}}
""".format("\n  ".join(entries), "\n  ".join(ready_to_convert))

def main():
    parser = argparse.ArgumentParser(description="")
    parser.add_argument("dot_file", help = "path to the dot file")
    args = parser.parse_args()
    dot_file = args.dot_file

    converted_modules = get_converted_modules()
    with open(dot_file, "r") as f:
        lines = f.readlines()
        g = Bp2BuildGraph(lines, converted_modules)
        print(g)

if __name__ == "__main__":
    main()
