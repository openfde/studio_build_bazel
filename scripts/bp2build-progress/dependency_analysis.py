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
"""Utility functions to produce module or module type dependency graphs using json-module-graph or queryview."""

import json
import os
import os.path
import subprocess
import xml.etree.ElementTree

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
    "java_defaults",
    "ndk_prebuilt_static_stl",
    "ndk_library",
])

SRC_ROOT_DIR = os.path.abspath(__file__ + "/../../../../..")


def prep_dependency_graph(use_queryview):
  module_info_target = "queryview" if use_queryview else "json-module-graph"

  # Run soong to build json-module-graph/queryview and bp2build/soong_injection
  subprocess.check_output(
      [
          "build/soong/soong_ui.bash",
          "--make-mode",
          "--skip-soong-tests",
          "bp2build",
          module_info_target,
      ],
      cwd=SRC_ROOT_DIR,
      env={
          # Use aosp_arm as the canonical target product.
          "TARGET_PRODUCT": "aosp_arm",
          "TARGET_BUILD_VARIANT": "userdebug",
      },
  )


def generate_module_info(module, use_queryview):
  prep_dependency_graph(use_queryview)
  module_info = None
  if use_queryview:
    result = subprocess.check_output(
        [
            "tools/bazel", "query", "--config=ci", "--config=queryview",
            "--output=xml",
            'deps(attr("soong_module_name", "^{}$", //...))'.format(module)
        ],
        cwd=SRC_ROOT_DIR,
    )
    module_graph = xml.etree.ElementTree.fromstring(result)
    module_info = module_graph
  else:
    # Run query.sh on the module graph for the top level module
    result = subprocess.check_output(
        [
            "build/bazel/json_module_graph/query.sh", "fullTransitiveDeps",
            "out/soong/module-graph.json", module
        ],
        cwd=SRC_ROOT_DIR,
    )
    module_graph = json.loads(result)
    module_info = module_graph

  # Parse the list of converted module names from bp2build
  converted_modules = []
  with open(
      os.path.join(
          SRC_ROOT_DIR,
          "out/soong/soong_injection/metrics/converted_modules.txt")) as f:
    # Read line by line, excluding comments.
    # Each line is a module name.
    ret = [line.strip() for line in f.readlines() if not line.startswith("#")]
  converted_modules = set(ret)

  return module_info, converted_modules


def generate_module_type_info(module_type):
  prep_dependency_graph(False)
  # Run query.sh on the module graph for the top level module type
  result = subprocess.check_output(
      [
          "build/bazel/json_module_graph/query.sh",
          "fullTransitiveModuleTypeDeps", "out/soong/module-graph.json",
          module_type
      ],
      cwd=SRC_ROOT_DIR,
  )
  module_graph = json.loads(result)
  module_info = module_graph
  return module_info


def is_windows_variation(module):
  dep_variations = module.get("Variations")
  dep_variation_os = ""
  if dep_variations != None:
    dep_variation_os = dep_variations.get("os")
  return dep_variation_os == "windows"
