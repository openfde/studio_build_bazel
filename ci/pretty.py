#!/usr/bin/env python3

# Copyright (C) 2022 The Android Open Source Project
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

import csv
import sys
from typing import Callable

NA = "--:--"


def mark_if_clean(line: dict) -> dict:
  if "CLEAN " in line['build_type']:
    line["description"] = "CLEAN " + line["description"]
    line["build_type"] = line["build_type"].replace("CLEAN ", "")
  return line


with open(sys.argv[1]) as f:
  lines = [mark_if_clean(line) for line in csv.DictReader(f) if
           line["run"] == "0"]

for line in lines:
  if line["build_result"] != "SUCCESS":
    print(f"{line['build_result']}: "
          f"{line['description']} / {line['build_type']}")


def groupby(xs: list[dict], keyfn: Callable[[dict], str]) -> dict[
  str, list[dict]]:
  grouped = {}
  for x in xs:
    k = keyfn(x)
    grouped.setdefault(k, []).append(x)
  return grouped


by_cuj = groupby(lines, lambda l: l["description"])
by_cuj_by_build_type = {
    k: groupby(v, lambda l: l["build_type"]) for k, v in
    by_cuj.items()}

build_types = []
for line in lines:
  build_type = line["build_type"]
  if build_type not in build_types:
    build_types.append(line["build_type"])


def pretty_time(s):
  if s.startswith("0:"):
    s = s[2:]
  if s.startswith("0"):
    s = s[1:]
  if s.find(".") > 0:
    return s[0:s.find(".")]
  else:
    return s


header = " " * 50
for build_type in build_types:
  header = f"{header} {build_type:20}"
print(header)

for cuj, by_build_type in by_cuj_by_build_type.items():
  targets = next(iter(by_build_type.values()))[0]["targets"]
  desc = f"{cuj} and m {targets}"
  row = f"{desc:50}"
  for build_type in build_types:
    lines = by_build_type.get(build_type)
    time = NA if not lines else pretty_time(lines[-1]['time'])
    row = f"{row} {time:20}"
  print(row)
