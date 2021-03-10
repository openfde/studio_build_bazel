#!/usr/bin/python3

# This script rsyncs generated bp2build BUILD files from out/soong/bp2build to
# the top level AOSP source tree. It can also delete these files from the source
# tree.
#
# Write BUILD files in declared packages:  ./build/bazel/scripts/bp2build-sync.py write
# Remove BUILD files in declared packages: ./build/bazel/scripts/bp2build-sync.py remove

import argparse
import glob
import json
import os
import subprocess
import sys
import shutil

AOSP_ROOT = os.path.abspath(os.path.dirname(__file__ +"/../../../../"))
BP2BUILD_MANIFEST = os.path.join(AOSP_ROOT, "out/soong/bp2build/MANIFEST")

def converted_build_files():
    '''Loads and parses the bp2build manifest file for the list of converted BUILD files.'''
    files = []
    with open(BP2BUILD_MANIFEST, 'r') as f:
        for build_file in f:
            build_file = build_file.strip()
            if os.path.basename(build_file) != "BUILD":
                # Not a BUILD file (bp2build generates other things too)
                continue
            # out/soong/bp2build/bionic/tests/headers/posix/BUILD
            #                   >--------------------------------<
            build_file = os.path.relpath(build_file, "out/soong/bp2build")
            if build_file == "BUILD":
                # Don't sync top level BUILD file.
                continue
            files += [build_file]
    return files

def write_build_files():
    '''Recursively write all BUILD files under the converted directories to the source tree.'''
    for f in converted_build_files():
        src_file = os.path.join(AOSP_ROOT, "out/soong/bp2build", f)
        dest_file = os.path.join(AOSP_ROOT, f)
        print("Writing " + dest_file)
        shutil.copyfile(src_file, dest_file)

def remove_build_files():
    '''Recursively remove all BUILD files under the converted directories.'''
    for f in converted_build_files():
        path = os.path.join(AOSP_ROOT, f)
        if os.path.exists(path):
            print("Removing " + f)
            os.remove(path)

def run(action):
    '''Primary entry point of this script.'''
    if action == "write":
        write_build_files()
    elif action =="remove":
        remove_build_files()
    else:
        # shouldn't happen, based on argparse's choices.
        sys.exit(1)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "action",
        choices=["write", "remove"],
        help="write or remove generated BUILD files")
    args = parser.parse_args()
    run(args.action)
