# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
import textwrap
import unittest
from io import StringIO

from clone import GoList
from clone import ModuleName
from clone import cloner
from clone import module_defs
from clone import name_in
from clone import type_in


class CloneTest(unittest.TestCase):
  def test_go_list(self):
    golist = GoList('''
        import blah
        package blue
        type X
        var (
          empty = []string{
          }
          more = []string{
            "a",
            "b", // comment
          }
        )
    '''.splitlines(keepends=True))
    L = len(golist.lines)

    with self.assertRaises(RuntimeError):
      golist.locate('non-existing')

    self.assertEqual(-1, golist.begin)
    self.assertEqual(-1, golist.end)

    with self.subTest('empty list'):
      golist.locate('empty')
      self.assertNotEqual(-1, golist.begin)
      self.assertNotEqual(-1, golist.end)
      self.assertEqual(golist.begin, golist.end)
      self.assertFalse(golist.has_module(ModuleName('a')))
    with self.subTest('add to empty list'):
      golist.prepend(ModuleName('a-1'), ModuleName('a-2'))
      self.assertEqual(2, golist.end - golist.begin)
      self.assertTrue(golist.has_module(ModuleName('a-1')))
      self.assertTrue(golist.has_module(ModuleName('a-2')))
      self.assertEqual(L + 2, len(golist.lines))
    with self.subTest('non-empty list'):
      golist.locate('more')
      self.assertEqual(2, golist.end - golist.begin)
      self.assertTrue(golist.has_module(ModuleName('a')))
      self.assertTrue(golist.has_module(ModuleName('b')))

  def test_clones(self):
    bp = textwrap.dedent('''
      //licence text
      alias=blah
      cc_library {
        out: ["dont"],
        name: "a",
        other: 45
      }
      genrule {
        name: "b",
        out: [
          "oph"
        ]
        other:  {
          name: 'not-a-name'
          blah: "nested"
        }
      }
      ''')
    with self.subTest('module_defs'):
      defs = list(module_defs(StringIO(bp)))
      self.assertEqual(len(defs), 2)
      name, content = defs[0]
      self.assertEqual(name, 'cc_library')
      self.assertEqual(content, textwrap.dedent('''
      cc_library {
        out: ["dont"],
        name: "a",
        other: 45
      }
      ''')[1:])
      name, content = defs[1]
      self.assertEqual(name, 'genrule')
      self.assertEqual(content, textwrap.dedent('''
      genrule {
        name: "b",
        out: [
          "oph"
        ]
        other:  {
          name: 'not-a-name'
          blah: "nested"
        }
      }
      ''')[1:])
    with self.subTest('non-existent'):
      cloners = cloner(StringIO(bp), name_in("not-a-name"))
      self.assertEqual(len(cloners), 0)
    with self.subTest('by type'):
      cloners = cloner(StringIO(bp), type_in("genrule"))
      self.assertEqual(len(cloners), 1)
      self.assertEqual(cloners[ModuleName('b')].substitute(suffix="test"),
                       textwrap.dedent('''
      genrule {
        name: "b-test",
        out: [
          "oph-test"
        ]
        other:  {
          name: 'not-a-name'
          blah: "nested"
        }
      }
      ''')[1:])
    with self.subTest('by name'):
      cloners = cloner(StringIO(bp), name_in("a", "b"))
      self.assertEqual(len(cloners), 2)
      self.assertEqual(cloners[ModuleName('a')].substitute(suffix="test"),
                       textwrap.dedent('''
      cc_library {
        out: ["dont"],
        name: "a-test",
        other: 45
      }
      ''')[1:])
