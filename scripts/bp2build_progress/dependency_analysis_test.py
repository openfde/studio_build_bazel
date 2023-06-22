#!/usr/bin/env python3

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
"""Tests for dependency_analysis.py."""

import dependency_analysis
import queryview_xml
import soong_module_json
import unittest


class DependencyAnalysisTest(unittest.TestCase):

  def test_visit_json_module_graph_post_order_visits_all_in_post_order(self):
    graph = [
        soong_module_json.make_module('q', 'module', [
            soong_module_json.make_dep('a'),
            soong_module_json.make_dep('b'),
        ]),
        soong_module_json.make_module('a', 'module', [
            soong_module_json.make_dep('b'),
            soong_module_json.make_dep('c'),
        ], json_props=[
            soong_module_json.make_property('Defaults'),
            soong_module_json.make_property('Sdk_version'),
            soong_module_json.make_property('Visibility'),
            soong_module_json.make_property('Certificate'),
          ],
        ),
        soong_module_json.make_module('b', 'module', [
            soong_module_json.make_dep('d'),
        ], json_props=[
            soong_module_json.make_property('Name'),
          ],
        ),
        soong_module_json.make_module('c', 'module', [
            soong_module_json.make_dep('e'),
        ]),
        soong_module_json.make_module('d', 'module', [], json_props=[
            soong_module_json.make_property('Manifest'),
          ],
        ),
        soong_module_json.make_module('e', 'module', []),
    ]

    def only_a(json):
      return json['Name'] == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module['Name'])

    converted_modules = {'a', 'c', 'd'}
    props_by_converted_module_type_dict = {}

    def collect_props_by_converted_module_type(module):
     module_name = module['Name']
     module_type = module['Type']
     if module_name in converted_modules:
      props = set(prop for prop in dependency_analysis.get_property_names(module))
      if module_type not in props_by_converted_module_type_dict:
        props_by_converted_module_type_dict[module_type] = props
      else:
        props_by_converted_module_type_dict[module_type].update(props)

    dependency_analysis.visit_json_module_graph_post_order(
        graph, set(), False, only_a, visit, collect_props_by_converted_module_type)

    expected_visited = ['d', 'b', 'e', 'c', 'a']
    expected_props_by_converted_module_type_dict = {}
    expected_props_by_converted_module_type_dict['module'] = {'Defaults', 'Sdk_version', 'Visibility', 'Certificate', 'Manifest'}

    self.assertDictEqual(props_by_converted_module_type_dict, expected_props_by_converted_module_type_dict)
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_json_module_graph_post_order_skips_ignored_by_name_and_transitive(
      self):
    graph = [
        soong_module_json.make_module('a', 'module', [
            soong_module_json.make_dep('b'),
            soong_module_json.make_dep('c'),
        ]),
        soong_module_json.make_module('b', 'module', [
            soong_module_json.make_dep('d'),
        ], json_props=[
            soong_module_json.make_property('Name'),
            soong_module_json.make_property('Srcs'),
          ],
        ),
        soong_module_json.make_module('c', 'module', [
            soong_module_json.make_dep('e'),
        ], json_props=[
            soong_module_json.make_property("Static_libs"),
          ],
        ),
        soong_module_json.make_module('d', 'module', []),
        soong_module_json.make_module('e', 'module', []),
    ]

    def only_a(json):
      return json['Name'] == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module['Name'])

    converted_modules = {'a', 'c', 'd'}
    props_by_converted_module_type_dict = {}

    def collect_props_by_converted_module_type(module):
     module_name = module['Name']
     module_type = module['Type']
     if module_name in converted_modules:
      props = set(prop for prop in dependency_analysis.get_property_names(module))
      if module_type not in props_by_converted_module_type_dict:
        props_by_converted_module_type_dict[module_type] = props
      else:
        props_by_converted_module_type_dict[module_type].update(props)

    dependency_analysis.visit_json_module_graph_post_order(
        graph, set('b'), False, only_a, visit, collect_props_by_converted_module_type)

    expected_visited = ['e', 'c', 'a']
    expected_props_by_converted_module_type_dict = {}
    expected_props_by_converted_module_type_dict['module'] = {"Static_libs"}

    self.assertDictEqual(props_by_converted_module_type_dict, expected_props_by_converted_module_type_dict)
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_json_module_graph_post_order_skips_defaults_and_transitive(
      self):
    graph = [
        soong_module_json.make_module('a', 'module', [
            soong_module_json.make_dep('b'),
            soong_module_json.make_dep('c'),
        ], json_props=[
            soong_module_json.make_property('Static_Libs'),
            soong_module_json.make_property('Srcs'),
          ],
        ),
        soong_module_json.make_module('b', 'module_defaults', [
            soong_module_json.make_dep('d'),
        ], json_props=[
            soong_module_json.make_property('Name'),
            soong_module_json.make_property('Srcs'),
          ],
        ),
        soong_module_json.make_module('c', 'module', [
            soong_module_json.make_dep('e'),
        ]),
        soong_module_json.make_module('d', 'module', []),
        soong_module_json.make_module('e', 'module', []),
    ]

    def only_a(json):
      return json['Name'] == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module['Name'])

    converted_modules = {'a', 'b', 'c'}
    props_by_converted_module_type_dict = {}

    def collect_props_by_converted_module_type(module):
     module_name = module['Name']
     module_type = module['Type']
     if module_name in converted_modules:
      props = set(prop for prop in dependency_analysis.get_property_names(module))
      if module_type not in props_by_converted_module_type_dict:
        props_by_converted_module_type_dict[module_type] = props
      else:
        props_by_converted_module_type_dict[module_type].update(props)

    dependency_analysis.visit_json_module_graph_post_order(
        graph, set(), False, only_a, visit, collect_props_by_converted_module_type)
    expected_visited = ['e', 'c', 'a']
    expected_props_by_converted_module_type_dict = {}
    expected_props_by_converted_module_type_dict['module'] = {'Srcs', 'Static_Libs'}

    self.assertDictEqual(props_by_converted_module_type_dict, expected_props_by_converted_module_type_dict)
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_json_module_graph_post_order_skips_windows_and_transitive(
      self):
    windows_variation = soong_module_json.make_variation('os', 'windows')
    graph = [
        soong_module_json.make_module('a', 'module', [
            soong_module_json.make_dep('b', variations=[windows_variation]),
            soong_module_json.make_dep('c'),
        ], json_props=[
            soong_module_json.make_property('Srcs')
          ],
        ),
        soong_module_json.make_module(
            'b',
            'module',
            [
                soong_module_json.make_dep('d'),
            ],
            variations=[windows_variation],
        ),
        soong_module_json.make_module('c', 'module', [
            soong_module_json.make_dep('e'),
        ]),
        soong_module_json.make_module('d', 'module', []),
        soong_module_json.make_module('e', 'module', []),
    ]

    def only_a(json):
      return json['Name'] == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module['Name'])

    converted_modules = {'a', 'b'}
    props_by_converted_module_type_dict = {}

    def collect_props_by_converted_module_type(module):
     module_name = module['Name']
     module_type = module['Type']
     if module_name in converted_modules:
      props = set(prop for prop in dependency_analysis.get_property_names(module))
      if module_type not in props_by_converted_module_type_dict:
        props_by_converted_module_type_dict[module_type] = props
      else:
        props_by_converted_module_type_dict[module_type].update(props)

    dependency_analysis.visit_json_module_graph_post_order(
        graph, set(), False, only_a, visit, collect_props_by_converted_module_type)

    expected_visited = ['e', 'c', 'a']
    expected_props_by_converted_module_type_dict = {}
    expected_props_by_converted_module_type_dict['module'] = {'Srcs'}

    self.assertDictEqual(props_by_converted_module_type_dict, expected_props_by_converted_module_type_dict)
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_json_module_graph_post_order_skips_prebuilt_tag_deps(self):
    graph = [
        soong_module_json.make_module('a', 'module', [
            soong_module_json.make_dep(
                'b', 'android.prebuiltDependencyTag {BaseDependencyTag:{}}'),
            soong_module_json.make_dep('c'),
        ], json_props=[
            soong_module_json.make_property('Name')
          ],
        ),
        soong_module_json.make_module('b', 'module', [
            soong_module_json.make_dep('d'),
        ]),
        soong_module_json.make_module('c', 'module', [
            soong_module_json.make_dep('e'),
        ]),
        soong_module_json.make_module('d', 'module', [], json_props=[
          soong_module_json.make_property('Srcs')
          ],
        ),
        soong_module_json.make_module('e', 'module', []),
    ]

    def only_a(json):
      return json['Name'] == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module['Name'])

    converted_modules = {'a', 'd'}
    props_by_converted_module_type_dict = {}

    def collect_props_by_converted_module_type(module):
     module_name = module['Name']
     module_type = module['Type']
     if module_name in converted_modules:
      props = set(prop for prop in dependency_analysis.get_property_names(module))
      if module_type not in props_by_converted_module_type_dict:
        props_by_converted_module_type_dict[module_type] = props
      else:
        props_by_converted_module_type_dict[module_type].update(props)

    dependency_analysis.visit_json_module_graph_post_order(
        graph, set(), False, only_a, visit, collect_props_by_converted_module_type)

    expected_visited = ['e', 'c', 'a']
    expected_props_by_converted_module_type_dict = {}
    expected_props_by_converted_module_type_dict['module'] = {'Name', 'Srcs'}

    self.assertDictEqual(props_by_converted_module_type_dict, expected_props_by_converted_module_type_dict)
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_json_module_graph_post_order_no_infinite_loop_for_self_dep(
      self):
    graph = [
        soong_module_json.make_module('a', 'module',
                                      [soong_module_json.make_dep('a')], json_props=[soong_module_json.make_property('Name')]),
    ]

    def only_a(json):
      return json['Name'] == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module['Name'])

    converted_modules = {'a'}
    props_by_converted_module_type_dict = {}

    def collect_props_by_converted_module_type(module):
     module_name = module['Name']
     module_type = module['Type']
     if module_name in converted_modules:
      props = set(prop for prop in dependency_analysis.get_property_names(module))
      if module_type not in props_by_converted_module_type_dict:
        props_by_converted_module_type_dict[module_type] = props
      else:
        props_by_converted_module_type_dict[module_type].update(props)

    dependency_analysis.visit_json_module_graph_post_order(
        graph, set(), False, only_a, visit, collect_props_by_converted_module_type)

    expected_visited = ['a']
    expected_props_by_converted_module_type_dict = {}
    expected_props_by_converted_module_type_dict['module'] = {'Name'}

    self.assertDictEqual(props_by_converted_module_type_dict, expected_props_by_converted_module_type_dict)
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_json_module_graph_post_order_visits_all_variants(self):
    graph = [
        soong_module_json.make_module(
            'a',
            'module',
            [
                soong_module_json.make_dep('b'),
            ],
            variations=[soong_module_json.make_variation('m', '1')],
            json_props=[
              soong_module_json.make_property("Name"),
              soong_module_json.make_property("Srcs"),
            ]
        ),
        soong_module_json.make_module(
            'a',
            'module',
            [
                soong_module_json.make_dep('c'),
            ],
            variations=[soong_module_json.make_variation('m', '2')],
        ),
        soong_module_json.make_module('b', 'module', [
            soong_module_json.make_dep('d'),
        ]),
        soong_module_json.make_module('c', 'module', [
            soong_module_json.make_dep('e'),
        ]),
        soong_module_json.make_module('d', 'module', []),
        soong_module_json.make_module('e', 'module', []),
    ]

    def only_a(json):
      return json['Name'] == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module['Name'])

    converted_modules = {'a'}
    props_by_converted_module_type_dict = {}

    def collect_props_by_converted_module_type(module):
     module_name = module['Name']
     module_type = module['Type']
     if module_name in converted_modules:
      props = set(prop for prop in dependency_analysis.get_property_names(module))
      if module_type not in props_by_converted_module_type_dict:
        props_by_converted_module_type_dict[module_type] = props
      else:
        props_by_converted_module_type_dict[module_type].update(props)

    dependency_analysis.visit_json_module_graph_post_order(
        graph, set(), False, only_a, visit, collect_props_by_converted_module_type)

    expected_visited = ['d', 'b', 'a', 'e', 'c', 'a']
    expected_props_by_converted_module_type_dict = {}
    expected_props_by_converted_module_type_dict['module'] = {'Name', 'Srcs'}

    self.assertDictEqual(props_by_converted_module_type_dict, expected_props_by_converted_module_type_dict)
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_json_module_skips_filegroup_with_src_same_as_name(self):
    graph = [
        soong_module_json.make_module(
            'a',
            'filegroup',
            [
                soong_module_json.make_dep('b'),
            ],
            json_props=[
                soong_module_json.make_property(
                    name='Srcs',
                    values=['other_file'],
                ),
            ],
        ),
        soong_module_json.make_module(
            'b',
            'filegroup',
            json_props=[
                soong_module_json.make_property(
                    name='Srcs',
                    values=['b'],
                ),
            ],
        ),
    ]

    def only_a(json):
      return json['Name'] == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module['Name'])

    converted_modules = {'a'}
    props_by_converted_module_type_dict = {}

    def collect_props_by_converted_module_type(module):
     module_name = module['Name']
     module_type = module['Type']
     if module_name in converted_modules:
      props = set(prop for prop in dependency_analysis.get_property_names(module))
      if module_type not in props_by_converted_module_type_dict:
        props_by_converted_module_type_dict[module_type] = props
      else:
        props_by_converted_module_type_dict[module_type].update(props)

    dependency_analysis.visit_json_module_graph_post_order(
        graph, set(), False, only_a, visit, collect_props_by_converted_module_type)

    expected_visited = ['a']
    expected_props_by_converted_module_type_dict = {}
    expected_props_by_converted_module_type_dict['filegroup'] = {'Srcs'}

    self.assertDictEqual(props_by_converted_module_type_dict, expected_props_by_converted_module_type_dict)
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_json_module_graph_post_order_include_created_by(self):
    graph = [
        soong_module_json.make_module('a', 'module', [
            soong_module_json.make_dep('b'),
            soong_module_json.make_dep('c'),
        ], json_props=[
          soong_module_json.make_property('Name'),
          soong_module_json.make_property('Srcs'),
          soong_module_json.make_property('Resource_dirs'),
          ],
        ),
        soong_module_json.make_module('b', 'module', created_by='d'),
        soong_module_json.make_module('c', 'module', [
            soong_module_json.make_dep('e'),
        ], json_props=[
            soong_module_json.make_property('Defaults'),
            soong_module_json.make_property('Sdk_version'),
            soong_module_json.make_property('Visibility'),
            soong_module_json.make_property('Certificate'),
          ],
        ),
        soong_module_json.make_module('d', 'module', [], json_props=[
          soong_module_json.make_property('Name'),
          ],
        ),
        soong_module_json.make_module('e', 'module', [], json_props=[
          soong_module_json.make_property('Manifest'),
          ],
        ),
    ]

    def only_a(json):
      return json['Name'] == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module['Name'])

    converted_modules = {'a', 'c', 'd'}
    props_by_converted_module_type_dict = {}

    def collect_props_by_converted_module_type(module):
     module_name = module['Name']
     module_type = module['Type']
     if module_name in converted_modules:
      props = set(prop for prop in dependency_analysis.get_property_names(module))
      if module_type not in props_by_converted_module_type_dict:
        props_by_converted_module_type_dict[module_type] = props
      else:
        props_by_converted_module_type_dict[module_type].update(props)

    dependency_analysis.visit_json_module_graph_post_order(
        graph, set(), False, only_a, visit, collect_props_by_converted_module_type)

    expected_visited = ['d', 'b', 'e', 'c', 'a']
    expected_props_by_converted_module_type_dict = {}
    expected_props_by_converted_module_type_dict['module'] = {'Name', 'Srcs', 'Resource_dirs', 'Defaults', 'Sdk_version', 'Visibility', 'Certificate'}

    self.assertDictEqual(props_by_converted_module_type_dict, expected_props_by_converted_module_type_dict)
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_queryview_xml_module_graph_post_order_visits_all(self):
    graph = queryview_xml.make_graph([
        queryview_xml.make_module(
            '//pkg:a', 'a', 'module', dep_names=['//pkg:b', '//pkg:c']),
        queryview_xml.make_module(
            '//pkg:b', 'b', 'module', dep_names=['//pkg:d']),
        queryview_xml.make_module(
            '//pkg:c', 'c', 'module', dep_names=['//pkg:e']),
        queryview_xml.make_module('//pkg:d', 'd', 'module'),
        queryview_xml.make_module('//pkg:e', 'e', 'module'),
    ])

    def only_a(module):
      return module.name == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module.name)

    dependency_analysis.visit_queryview_xml_module_graph_post_order(
        graph, set(), only_a, visit)

    expected_visited = ['d', 'b', 'e', 'c', 'a']
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_queryview_xml_module_graph_post_order_skips_ignore_by_name(
      self):
    graph = queryview_xml.make_graph([
        queryview_xml.make_module(
            '//pkg:a', 'a', 'module', dep_names=['//pkg:b', '//pkg:c']),
        queryview_xml.make_module(
            '//pkg:b', 'b', 'module', dep_names=['//pkg:d']),
        queryview_xml.make_module(
            '//pkg:c', 'c', 'module', dep_names=['//pkg:e']),
        queryview_xml.make_module('//pkg:d', 'd', 'module'),
        queryview_xml.make_module('//pkg:e', 'e', 'module'),
    ])

    def only_a(module):
      return module.name == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module.name)

    dependency_analysis.visit_queryview_xml_module_graph_post_order(
        graph, set('b'), only_a, visit)

    expected_visited = ['e', 'c', 'a']
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_queryview_xml_module_graph_post_order_skips_default(self):
    graph = queryview_xml.make_graph([
        queryview_xml.make_module(
            '//pkg:a', 'a', 'module', dep_names=['//pkg:b', '//pkg:c']),
        queryview_xml.make_module(
            '//pkg:b', 'b', 'module_defaults', dep_names=['//pkg:d']),
        queryview_xml.make_module(
            '//pkg:c', 'c', 'module', dep_names=['//pkg:e']),
        queryview_xml.make_module('//pkg:d', 'd', 'module'),
        queryview_xml.make_module('//pkg:e', 'e', 'module'),
    ])

    def only_a(module):
      return module.name == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module.name)

    dependency_analysis.visit_queryview_xml_module_graph_post_order(
        graph, set(), only_a, visit)

    expected_visited = ['e', 'c', 'a']
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_queryview_xml_module_graph_post_order_skips_cc_prebuilt(self):
    graph = queryview_xml.make_graph([
        queryview_xml.make_module(
            '//pkg:a', 'a', 'module', dep_names=['//pkg:b', '//pkg:c']),
        queryview_xml.make_module(
            '//pkg:b', 'b', 'cc_prebuilt_library', dep_names=['//pkg:d']),
        queryview_xml.make_module(
            '//pkg:c', 'c', 'module', dep_names=['//pkg:e']),
        queryview_xml.make_module('//pkg:d', 'd', 'module'),
        queryview_xml.make_module('//pkg:e', 'e', 'module'),
    ])

    def only_a(module):
      return module.name == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module.name)

    dependency_analysis.visit_queryview_xml_module_graph_post_order(
        graph, set(), only_a, visit)

    expected_visited = ['e', 'c', 'a']
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_queryview_xml_module_graph_post_order_skips_filegroup_duplicate_name(
      self):
    graph = queryview_xml.make_graph([
        queryview_xml.make_module(
            '//pkg:a', 'a', 'module', dep_names=['//pkg:b', '//pkg:c']),
        queryview_xml.make_module(
            '//pkg:b', 'b', 'filegroup', dep_names=['//pkg:d'], srcs=['b']),
        queryview_xml.make_module(
            '//pkg:c', 'c', 'module', dep_names=['//pkg:e']),
        queryview_xml.make_module('//pkg:d', 'd', 'module'),
        queryview_xml.make_module('//pkg:e', 'e', 'module'),
    ])

    def only_a(module):
      return module.name == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module.name)

    dependency_analysis.visit_queryview_xml_module_graph_post_order(
        graph, set(), only_a, visit)

    expected_visited = ['e', 'c', 'a']
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_queryview_xml_module_graph_post_order_skips_windows(self):
    graph = queryview_xml.make_graph([
        queryview_xml.make_module(
            '//pkg:a', 'a', 'module', dep_names=['//pkg:b', '//pkg:c']),
        queryview_xml.make_module(
            '//pkg:b',
            'b',
            'module',
            dep_names=['//pkg:d'],
            variant='windows-x86'),
        queryview_xml.make_module(
            '//pkg:c', 'c', 'module', dep_names=['//pkg:e']),
        queryview_xml.make_module('//pkg:d', 'd', 'module'),
        queryview_xml.make_module('//pkg:e', 'e', 'module'),
    ])

    def only_a(module):
      return module.name == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module.name)

    dependency_analysis.visit_queryview_xml_module_graph_post_order(
        graph, set(), only_a, visit)

    expected_visited = ['e', 'c', 'a']
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_queryview_xml_module_graph_post_order_self_dep_no_infinite_loop(
      self):
    graph = queryview_xml.make_graph([
        queryview_xml.make_module(
            '//pkg:a',
            'a',
            'module',
            dep_names=['//pkg:b--variant1', '//pkg:c']),
        queryview_xml.make_module(
            '//pkg:b--variant1',
            'b',
            'module',
            variant='variant1',
            dep_names=['//pkg:b--variant2']),
        queryview_xml.make_module(
            '//pkg:b--variant2',
            'b',
            'module',
            variant='variant2',
            dep_names=['//pkg:d']),
        queryview_xml.make_module(
            '//pkg:c', 'c', 'module', dep_names=['//pkg:e']),
        queryview_xml.make_module('//pkg:d', 'd', 'module'),
        queryview_xml.make_module('//pkg:e', 'e', 'module'),
    ])

    def only_a(module):
      return module.name == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module.name)

    dependency_analysis.visit_queryview_xml_module_graph_post_order(
        graph, set(), only_a, visit)

    expected_visited = ['d', 'b', 'b', 'e', 'c', 'a']
    self.assertListEqual(visited_modules, expected_visited)

  def test_visit_queryview_xml_module_graph_post_order_skips_prebuilt_with_same_name(
      self):
    graph = queryview_xml.make_graph([
        queryview_xml.make_module(
            '//pkg:a',
            'a',
            'module',
            dep_names=['//other_pkg:prebuilt_a', '//pkg:b', '//pkg:c']),
        queryview_xml.make_module('//other_pkg:prebuilt_a', 'prebuilt_a',
                                  'prebuilt_module'),
        queryview_xml.make_module(
            '//pkg:b', 'b', 'module', dep_names=['//pkg:d']),
        queryview_xml.make_module(
            '//pkg:c', 'c', 'module', dep_names=['//pkg:e']),
        queryview_xml.make_module('//pkg:d', 'd', 'module'),
        queryview_xml.make_module('//pkg:e', 'e', 'module'),
    ])

    def only_a(module):
      return module.name == 'a'

    visited_modules = []

    def visit(module, _):
      visited_modules.append(module.name)

    dependency_analysis.visit_queryview_xml_module_graph_post_order(
        graph, set(), only_a, visit)

    expected_visited = ['d', 'b', 'e', 'c', 'a']
    self.assertListEqual(visited_modules, expected_visited)


if __name__ == '__main__':
  unittest.main()
