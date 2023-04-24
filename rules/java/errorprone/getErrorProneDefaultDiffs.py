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
import argparse
import os
from enum import Enum
from collections import defaultdict

class Severity(Enum):
  ENABLED_ERRORS=0
  ENABLED_WARNINGS=1
  DISABLED_CHECKS=2

def build_sets(filename):
  """
  Args:
    lines: list of strings returned by file_processing()

  Returns:
    sets_dic: a dictionary representing the Default Errorprone checks.
    severity (OFF, ERROR, WARN) maps to  a set of check_names
  """
  sets_dic = defaultdict(set)

  with open(filename) as f:
    lines = f.readlines()

  curr_severity = ""
  for line in lines:
    line = line[:-1]
    if line in ["DISABLED_CHECKS", "ENABLED_ERRORS", "ENABLED_WARNINGS"]:
      curr_severity = Severity[line]
    else:
      sets_dic[curr_severity].add(line)
  return sets_dic


def get_flag_diffs_dic(soong_file, bazel_file):
  """
  Args:
    soong_file: name of file containing the default checks in the Soong version
      of Error Prone
    bazel_file: ame of  file containing the default checks in the Bazel version
      of Error Prone


  Returns:
    checks_dic: a dictionary representing the Diffx between Soong and Bazel
    check_name maps to a severity (OFF, ERROR, WARN)
  """
  soong_dic = build_sets(soong_file)
  bazel_dic = build_sets(bazel_file)

  checks_dic = {}

  for sev in Severity:
    # Checks for this severity that are in Soong but not Bazel
    for check in soong_dic[sev] - bazel_dic[sev]:
      checks_dic[check] = sev
    # Checks for this severity that are in Bazel but not in Soong
    for check in bazel_dic[sev] - soong_dic[sev]:
      # If the flag is already in the dic, then it had a different severity in Soong
      # we want to keep Soong's severity
      if check not in checks_dic:
        checks_dic[check] = Severity.DISABLED_CHECKS

  return  checks_dic

def get_flag_severity_string(sev):
  if sev == Severity.ENABLED_ERRORS:
    return "ERROR"
  elif sev == Severity.ENABLED_WARNINGS:
    return "WARN"
  else:
    return "OFF"

def get_flags(flags_dic):
  """
  iterates over items in flags_dic and returns a list of the flags needed
  using the -Xep:<checkName>[:severity]

  Args:
    flags_dic: output from get_flags_dic.

  Returns:
    sevToFlagsDic: Dic mapping sevirities flags for checks that default to errors, warnings, off

  """

  sevToFlagsDic = defaultdict(list)

  for check_name, sev in flags_dic.items():
    flag = "-Xep:" + check_name + ":"+get_flag_severity_string(sev)
    sevToFlagsDic[sev].append(flag)

  sevToFlagsDic[Severity(0)].sort()
  sevToFlagsDic[Severity(1)].sort()
  sevToFlagsDic[Severity(2)].sort()

  return sevToFlagsDic

def output_as_bzl_file(flagsDic):
  filename =  os.path.dirname(os.path.abspath(__file__)) + "/errorprone_flags.bzl"

  with open(filename, 'w') as f:
    f.write("#  DO NOT MODIFY: This file is auto-generated\n")
    f.write("errorprone_soong_bazel_diffs = [\n")
    for sev in Severity:
      f.write("    # Errorprone {}\n".format(sev.name))
      for flag in flagsDic[sev]:
        f.write("    \"{}\",\n".format(flag))

    f.write("]\n")

def main():
  parser = argparse.ArgumentParser()
  parser.add_argument("--soong_file", required=True,
                      help="file containing the default checks in the "
                           "Soong version of Error Prone")
  parser.add_argument("--bazel_file",required=True,
                      help="file containing the default checks in the"
                           "Bazel version of the Error Prone")
  args = parser.parse_args()

  checks_dic = get_flag_diffs_dic(args.soong_file, args.bazel_file)
  flags_dic = get_flags(checks_dic)

  output_as_bzl_file(flags_dic)

if __name__ == '__main__':
  main()