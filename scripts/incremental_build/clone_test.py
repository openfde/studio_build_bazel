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
from clone import cloner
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

    golist.locate('empty')
    self.assertNotEqual(-1, golist.begin)
    self.assertNotEqual(-1, golist.end)
    self.assertEqual(golist.begin, golist.end)
    self.assertFalse(golist.has_module("a"))
    golist.insert_clones("a", 3)
    self.assertEqual(3, golist.end - golist.begin)
    self.assertTrue(golist.has_module("a-1"))
    self.assertTrue(golist.has_module("a-2"))
    self.assertTrue(golist.has_module("a-3"))
    self.assertEqual(L + 3, len(golist.lines))

    golist.locate('more')
    self.assertEqual(2, golist.end - golist.begin)
    self.assertTrue(golist.has_module("a"))
    self.assertTrue(golist.has_module("b"))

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
    with self.subTest('non-existent'):
      cloners = cloner(StringIO(bp), name_in("not-a-name"))
      self.assertEqual(len(cloners), 0)
    with self.subTest('by type'):
      cloners = cloner(StringIO(bp), type_in("genrule"))
      self.assertEqual(len(cloners), 1)
      self.assertEqual(cloners.get('b').substitute(n="test"),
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
      self.assertEqual(cloners['a'].substitute(n="test"),
                       textwrap.dedent('''
        cc_library {
          out: ["dont"],
          name: "a-test",
          other: 45
        }
    ''')[1:])

