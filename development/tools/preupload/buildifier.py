#!/usr/bin/env python3
# Copyright 2023 - The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the',  help='License');
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an',  help='AS IS' BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
import os
import subprocess
import sys
import shutil
from pathlib import Path


def main():
    # TODO(jansene): Make this check global and rely on prebuilt bazel
    if not shutil.which("bazel"):
        print("bazel not available, ignoring test")
        return 0

    # Get the list of files from the command line arguments
    files = [str(Path(x).absolute()) for x in sys.argv[1:] if is_bazel_file(x)]
    if not files:
        print("No Bazel files found, ignoring test")
        return 0

    try:
        subprocess.check_call(
            ["bazel", "run", "--", "@buildifier_prebuilt//:buildifier", "-mode=check"]
            + files
        )
    except subprocess.CalledProcessError as cpe:
        subprocess.check_call(
            ["bazel", "run", "--", "@buildifier_prebuilt//:buildifier", "-mode=fix"]
            + files
        )
        sys.exit(1)


def is_bazel_file(file_path):
    """Checks if the given file path corresponds to a Bazel file.

    Args:
        file_path: The path to the file.

    Returns:
        True if the file matches Bazel file naming patterns, False otherwise.
    """
    basename = os.path.basename(file_path)
    return (
        basename.endswith((".bzl", ".sky", ".bazel"))
        or basename in ("BUILD", "WORKSPACE", "WORKSPACE.bzlmod")
        or basename.startswith("BUILD.")
        or basename.startswith("WORKSPACE.")
        or basename.endswith(".oss")
    )


if __name__ == "__main__":
    main()
