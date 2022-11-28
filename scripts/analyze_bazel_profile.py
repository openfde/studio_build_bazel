#!/usr/bin/env python3
#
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
"""A tool to analyze Bazel metrics obtained during b runs.

This will call bazel analyze profile and obtain relevant metric 
information and create a relevant protobuf file that will be uploaded
to the metrics pipeline.
"""
import argparse
import os
import subprocess

def _get_default_output_path():
  out_dir = os.getenv("OUT_DIR")
  if not out_dir:
    out_dir = "out"
  return os.path.join(os.getenv("ANDROID_BUILD_TOP"), out_dir, "logs/bazel_metrics.pb")


def _get_default_profile_path():
  out_dir = os.getenv("OUT_DIR")
  if not out_dir:
    out_dir = "out"
  return os.path.join(os.getenv("ANDROID_BUILD_TOP"), out_dir, "logs/bazel_metrics-profile")

def _read_analyzed_profile(file):
	

def main():
  # Parse args
  parser = argparse.ArgumentParser(description="")
  parser.add_argument("profile_file", nargs="?",
                      default=_get_default_profile_path(),
                      help="The soong_metrics file created as part of the last build. " +
                      "Defaults to out/soong_build_metrics.pb")
  parser.add_argument("output_file", nargs="?",
  			default=_get_default_output_path(),
  			help="The path to write the metrics protobuf file to")
  args = parser.parse_args()
  profile_file = args.profile_file
  output_file = args.output_file
  
  if not os.path.exists(profile_file):
  	raise Exception("File " + profile_file + " not found. Did you run b?")
  # run analyze profile
  bazel_path = os.path.join(os.getenv("ANDROID_BUILD_TOP"), "build/bazel/bin/bazel")
  cmd = bazel_path + " analyze-profile " + profile_file + " > " + output_file
  subprocess.check_output(cmd, shell=True)
  
  
  #read in relevant fields
  
  #proto
  
  #write to file


if __name__ == "__main__":
  main()
