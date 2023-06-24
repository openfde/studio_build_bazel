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
import dataclasses
import re


@dataclasses.dataclass
class GoListLocator:
    """
    For the lines representing some GO source file, the window `[begin, end)`
    would be the source code that defines a Go `[]string`
    """

    lines: list[str]
    begin: int = -1
    end: int = -1
    left_pad: str = ""

    def __contains__(self, item: str) -> bool:
        quoted = f'"{item}"'
        for i in range(self.begin, self.end):
            if quoted in self.lines[i]:
                return True
        return False

    def prepend(self, items: list[str]):
        clones = [f'{self.left_pad}"{module}",\n' for module in items]
        self.lines = self.lines[0 : self.begin] + clones + self.lines[self.begin :]
        self.end += len(items)

    def locate(self, listname: str):
        start = re.compile(r"^\s*{l}\s=\s*\[]string\{{\s*$".format(l=listname))
        self.begin = -1
        for i, line in enumerate(self.lines):
            if self.begin == -1:
                if start.match(line):
                    self.begin = i + 1
            else:
                if line.strip() == "}":
                    self.end = i
                    return
                else:
                    real_item = line.lstrip(" \t")
                    self.left_pad = line[: line.index(real_item)]

        raise RuntimeError(f"{listname} not found")
