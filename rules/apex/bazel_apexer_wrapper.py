#!/usr/bin/env python
#
# Copyright (C) 2021 The Android Open Source Project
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

import argparse
import os
import shutil
import subprocess
import sys
import tempfile
import json

def main(argv):
    '''Build a staging directory, and then call apexer.

    When running a command in bazel, the command will be run inside an execroot,
    and only see symlinks to its input files instead of regular files.

    When apexer is run this way, it won't follow the symlinks, and just produce
    an apex file full of symlinks instead of real files.

    This script takes a list of files (which will be symlinks) and the paths that
    they should have when put in a staging directory, assembles the staging directory,
    and then runs the rest of it's arguments as a separate command. This is so that
    when the staging directory is assembled, it's not comprised of symlinks.

    The first argument to this script must be the path to a file containing a json
    dictionary mapping input files to their path in the staging directory. The second
    to last argument will be replaced with the path to this staging directory.

    Example:
    bazel_apexer_wrapper apex_file_mapping.json path/to/apexer --various-apexer-flags THIS_WILL_BE_REPLACED path/to/out.apex.unsigned
    '''
    if len(argv) < 3 or argv[-1].startswith('-') or argv[-2].startswith('-') or not os.path.isfile(argv[0]):
        sys.exit('Invalid input to bazel_apexer_wrapper. Need at least the mapping file and the required apexer arguments.')

    with open(argv[0], 'r') as f:
        file_mapping = json.load(f)
    argv = argv[1:]

    with tempfile.TemporaryDirectory() as staging_dir:
        for path_in_bazel, path_in_apex in file_mapping.items():
            path_in_apex = os.path.join(staging_dir, path_in_apex)
            os.makedirs(os.path.dirname(path_in_apex), exist_ok=True)

            # This copyfile will follow the symlinks in path_in_bazel,
            # and produce a regular file (not a symlink) at path_in_apex
            shutil.copyfile(path_in_bazel, path_in_apex)
        argv[-2] = staging_dir

        result = subprocess.run(argv)

    sys.exit(result.returncode)

if __name__ == '__main__':
    main(sys.argv[1:])
