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
import unittest

from go_list_locator import GoListLocator


class GoListLocatorTest(unittest.TestCase):
    def setUp(self) -> None:
        self.locator = GoListLocator(
            """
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
    """.splitlines(
                keepends=True
            )
        )
        self.original_size = len(self.locator.lines)

    def test_no_existing(self):
        with self.assertRaises(RuntimeError):
            self.locator.locate("non-existing")

        self.assertEqual(-1, self.locator.begin)
        self.assertEqual(-1, self.locator.end)

    def test_empty_list(self):
        self.locator.locate("empty")
        self.assertNotEqual(-1, self.locator.begin)
        self.assertNotEqual(-1, self.locator.end)
        self.assertEqual(self.locator.begin, self.locator.end)
        self.assertFalse("a" in self.locator)

    def test_add_to_empty_list(self):
        self.locator.locate("empty")
        self.locator.prepend(["a-1", "a-2"])
        self.assertEqual(2, self.locator.end - self.locator.begin)
        self.assertTrue("a-1" in self.locator)
        self.assertTrue("a-2" in self.locator)
        self.assertEqual(self.original_size + 2, len(self.locator.lines))

    def test_non_empty_list(self):
        self.locator.locate("more")
        self.assertEqual(2, self.locator.end - self.locator.begin)
        self.assertTrue("a" in self.locator)
        self.assertTrue("b" in self.locator)
