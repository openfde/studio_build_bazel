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

"""Copies ninja file information to another directory for processing.

Usage:
  ./collect.py [ninja_file] [dest_directory]
"""

import argparse
import os
import subprocess
import pathlib
import shutil

def subninja_files(ninja_file_path):
    subninja_files = []
    ninja_file = open(ninja_file_path, 'r')
    for line in ninja_file.readlines():
        if line.startswith("subninja "):
            subninja_files += [line[len("subninja "):].strip()]
    return subninja_files

def main():
    parser = argparse.ArgumentParser(description="")
    parser.add_argument("ninja_file", help = "")
    parser.add_argument("dest_directory", help = "")
    args = parser.parse_args()

    dest = args.dest_directory
    if not os.path.isdir(dest):
        raise Exception("invalid destination directory " + dest)
    main_ninja_basename = pathlib.Path(args.ninja_file).name
    shutil.copy2(args.ninja_file, os.path.join(dest, main_ninja_basename))

    for subninja_file in subninja_files(args.ninja_file):
        parent_dir = pathlib.Path(subninja_file).parent
        dest_dir = os.path.join(dest, parent_dir)
        pathlib.Path(dest_dir).mkdir(parents=True, exist_ok=True)
        shutil.copy2(subninja_file, os.path.join(dest, subninja_file))


if __name__ == '__main__':
    main()

