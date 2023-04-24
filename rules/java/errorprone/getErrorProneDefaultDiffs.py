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

severities = [
  "ERROR",
  "WARN",
  "OFF",
]

def file_processing(filename):
  """
  Args:
    filename: file containing disassembled code from the
      BuiltInCheckerSuppliers.class

  Returns:
    returns a list of strings that are comments from the file
  """
  ret = []
  with open(filename) as f:
    lines = f.readlines()

  if len(lines) == 0:
    return

  for l in lines:
    data = l.split("// ")
    if len(data) == 2:
      ret.append(data[1][:-1])

  return ret

def get_check_name(str):
  return str.split("/")[-1]

def build_sets(lines):
  """
  Args:
    lines: list of strings returned by file_processing()

  Returns:
    sets_dic: a dictionary representing the Default Errorprone checks.
    severity (OFF, ERROR, WARN) maps to  a set of check_names
  """
  sets_dic = {
      severities[0]: set(),
      severities[1]: set(),
      severities[2]: set(),
  }

  start = lines.index("class java/lang/Class")
  curr_severity = 0

  for i in range(start + 1, len(lines)):
    line = lines[i]
    if line == "class java/lang/Class":
      curr_severity += 1
    elif line.split()[0] == "class":
        sets_dic[severities[curr_severity]].add(get_check_name(line))
  return sets_dic


def get_flag_diffs_dic(soong_file, bazel_file):
  """
  Args:
    soong_file: name of .txt file containing disassembled code
      for the Soong version of the BuiltInCheckerSuppliers.class
    bazel_file: name of .txt file containing disassembled code for
      for the Soong version of the BuiltInCheckerSuppliers.class


  Returns:
    flags_dic: a dictionary representing the Diff in Flags between Soong and Bazel
    check_name maps to a severity (OFF, ERROR, WARN)


  """
  soong_dic = build_sets(file_processing(soong_file))
  bazel_dic = build_sets(file_processing(bazel_file))

  flags_dic = {}

  for severity in severities:
    # Checks for this severity that are in Soong but not Bazel
    for check in soong_dic[severity] - bazel_dic[severity]:
      flags_dic[check] = severity
    # Checks for this severity that are in Bazel but not in Soong
    for check in bazel_dic[severity] - soong_dic[severity]:
      # If the flag is already in the dic, then it had a different severity in Soong
      # we want to keep Soong's severity
      if check not in flags_dic:
        flags_dic[check] = severities[2] # OFF

  return  flags_dic

def get_flags(flags_dic):
  """
  iterates over items in flags_dic and returns a list of the flags needed
  using the -Xep:<checkName>[:severity]

  Args:
    flags_dic: output from get_flags_dic.

  Returns:
    res: tuple of list of flags for checks that default to errors, warnings, off

  """
  error_flags = []
  warning_flags = []
  off_flags = []
  for check_name, sev in flags_dic.items():
    flag = "-Xep:" + check_name + ":"+sev
    if sev == severities[0]:
      error_flags.append(flag)
    elif sev == severities[1]:
      warning_flags.append(flag)
    else:
      off_flags.append(flag)

  error_flags.sort()
  warning_flags.sort()
  off_flags.sort()

  return error_flags, warning_flags, off_flags

def output_as_bzl_file(flags):
  filename =  os.path.dirname(os.path.abspath(__file__)) + "/errorprone_flags.bzl"

  with open(filename, 'w') as f:
    f.write("#  DO NOT MODIFY: This file is auto-generated\n")
    f.write("errorprone_soong_bazel_diffs = [\n")
    f.write("    # Errorprone default severity ERROR\n")
    for flag in flags[0]:
      f.write("    \"{}\",\n".format(flag))
    f.write("    # Errorprone default severity WARNING\n")
    for flag in flags[1]:
      f.write("    \"{}\",\n".format(flag))
    f.write("    # Errorprone default severity DISABLED\n")
    for flag in flags[2]:
      f.write("    \"{}\",\n".format(flag))

    f.write("]\n")

def main():
  parser = argparse.ArgumentParser()
  parser.add_argument("--soong_file", required=True,
                      help="file containing disassembled java code for the"
                           "Soong version of the BuiltInCheckerSuppliers.class")
  parser.add_argument("--bazel_file",required=True,
                      help="file containing disassembled java code for the"
                           "Bazel version of the BuiltInCheckerSuppliers.class")
  args = parser.parse_args()

  flags_dic = get_flag_diffs_dic(args.soong_file, args.bazel_file)
  flags_list = get_flags(flags_dic)

  output_as_bzl_file(flags_list)

if __name__ == '__main__':
  main()