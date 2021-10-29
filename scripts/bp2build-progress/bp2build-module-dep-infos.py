#!/usr/bin/env python3
#
# Copyright (C) 2022 The Android Open Source Project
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
"""A script to produce a csv report of all modules of a given type.

Each output row details, for a given module, the list of module types it depends
on and,
for each module type, the list of attributes that are used within the dependency
tree of the module.
For java modules, a list of source file types is also provided.
The script allows to ignore certain dependency edges based on the target module
name, or the
dependency tag name. The modules ignored by this process are listed in their own
column in the output csv.

Usage:
  ./bp2build-module-dep-infos.py -m <module type>
                                 --ignore_by_name <modules to ignore>
                                 --ignore_by_tag <dependency tags to ignore>

"""

import argparse
import collections
import csv
import dependency_analysis
import queue
import sys

_ModuleTypeInfo = collections.namedtuple(
    "_ModuleTypeInfo",
    [
        # set of all module types that a given module depends on
        "transitive_module_deps",
        # set of modules that were ignored during dependency tree traversal
        # due to a given dependency tag ignore list
        "tag_ignored_deps",
        # set of modules that were ignored during dependency tree traversal
        # due to a given module name ignore list
        "name_ignored_deps",
        # map of module type to the set of attributes used by modules
        # of the given type in the dependency tree.
        "type_to_attributes",
        # [java modules only] list of source file extensions used by this module.
        "java_source_extensions",
    ])

_DependencyRelation = collections.namedtuple("_DependencyRelation", [
    "transitive_dependency",
    "top_level_module",
])


def get_java_source_extensions(module):
  if ("Module" in module and "Java" in module["Module"] and
      "SourceExtensions" in module["Module"]["Java"] and
      module["Module"]["Java"]["SourceExtensions"]):
    return module["Module"]["Java"]["SourceExtensions"]
  return []


def get_set_properties(module):
  set_properties = []
  if ("Module" in module and "Android" in module["Module"] and
      "SetProperties" in module["Module"]["Android"] and module["Type"]):
    for prop in module["Module"]["Android"]["SetProperties"]:
      set_properties.append(prop["Name"])
  return set_properties


def module_type_info_from_json(module_graph, module_type, ignored_dep_tags,
                               ignored_dep_names):
  """Builds a map of module name to _ModuleTypeInfo for each module of module_type

     in module_graph through a BFS of each module dependency. Edges tagged with
     tags in ignored_dep_tags
     and edges pointing to modules in ignored_dep_names are not followed.
  """
  module_graph_map = dict()
  # This is a queue of pairs of (top level modules of module_type, transitive dependency)
  # The code is really doing one BFS per top level module for simplicity but a little bit of
  # memoization could go a long way to optimize runtime at the cost of memory.
  q = queue.Queue()
  for module in module_graph:
    if dependency_analysis.is_windows_variation(module):
      continue
    module_graph_map[module["Name"]] = module
    if module["Type"] == module_type:
      q.put(
          _DependencyRelation(
              transitive_dependency=module["Name"],
              top_level_module=module["Name"]))

  visited = set()
  type_infos = {}
  while not q.empty():
    module_name, top_level_module = q.get()
    visited.add((module_name, top_level_module))
    module = module_graph_map[module_name]
    if module_name == top_level_module:
      type_infos[module_name] = _ModuleTypeInfo(
          transitive_module_deps=set(),
          tag_ignored_deps=set(),
          name_ignored_deps=set(),
          type_to_attributes=collections.defaultdict(set),
          java_source_extensions=set())
    if module["Type"] in dependency_analysis.IGNORED_KINDS:
      continue
    if dependency_analysis.is_windows_variation(module):
      continue

    type_infos[top_level_module].java_source_extensions.update(
        get_java_source_extensions(module))

    type_infos[top_level_module].type_to_attributes[module["Type"]].update(
        get_set_properties(module))

    for dep in module["Deps"]:
      dep_name = dep["Name"]
      dep_tag = dep["Tag"]
      if dep_name == module_name or module_graph_map[dep_name][
          "Type"] in dependency_analysis.IGNORED_KINDS:
        continue
      if dep_tag in ignored_dep_tags:
        type_infos[top_level_module].tag_ignored_deps.add(dep_name)
        continue
      if dep_name in ignored_dep_names:
        type_infos[top_level_module].name_ignored_deps.add(dep_name)
        continue
      type_infos[top_level_module].transitive_module_deps.add(
          module_graph_map[dep_name]["Type"])
      if (dep_name, top_level_module) not in visited:
        q.put(_DependencyRelation(dep_name, top_level_module))
  return type_infos


def main():
  parser = argparse.ArgumentParser(description="")
  parser.add_argument("--module_type", "-m", help="name of Soong module type.")
  parser.add_argument(
      "--ignore_by_tag",
      type=str,
      default="",
      required=False,
      help="Comma-separated list. When building the tree of transitive dependencies, will not follow dependency edges with the tags listed by this flag."
  )
  parser.add_argument(
      "--ignore_by_name",
      type=str,
      default="",
      required=False,
      help="Comma-separated list. When building the tree of transitive dependencies, will not follow dependency edges pointing to module names listed by this flag."
  )
  args = parser.parse_args()

  module_type = args.module_type
  ignore_by_tag = args.ignore_by_tag
  ignore_by_name = args.ignore_by_name

  module_graph = dependency_analysis.generate_module_type_info(module_type)
  info_types = module_type_info_from_json(module_graph, module_type,
                                          ignore_by_tag.split(","),
                                          ignore_by_name.split(","))
  writer = csv.writer(sys.stdout)
  writer.writerow([
      "module name", "dependency types", "tag-ignored dependencies",
      "name-ignored dependencies", "java source extensions", "attributes"
  ])
  for module, module_type_info in info_types.items():
    writer.writerow([
        module,
        ("[\"%s\"]" % '", "'.join(module_type_info.transitive_module_deps)
         if len(module_type_info.transitive_module_deps) else "[]"),
        ("[\"%s\"]" % '", "'.join(module_type_info.tag_ignored_deps)
         if len(module_type_info.tag_ignored_deps) else "[]"),
        ("[\"%s\"]" % '", "'.join(module_type_info.name_ignored_deps)
         if len(module_type_info.name_ignored_deps) else "[]"),
        ("[\"%s\"]" % '", "'.join(module_type_info.java_source_extensions)
         if len(module_type_info.java_source_extensions) else "[]"),
        ("[\"%s\"]" % '"\n"'.join([
            "%s: %s" % (mtype, ",".join(attributes)) for mtype, attributes in
            module_type_info.type_to_attributes.items()
        ]) if len(module_type_info.type_to_attributes) else "[]"),
    ])


if __name__ == "__main__":
  main()
