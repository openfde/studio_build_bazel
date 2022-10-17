#!/usr/bin/env python3
#
# Copyright (C) 2022 The Android Open Source Project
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
# limitations under the License."""
"""Helper functions and types for command processing for difftool."""

import collections
import csv
import os
import pathlib


class CommandInfo:
  """Contains information about an action commandline."""

  def __init__(self, tool, args):
    self.tool = tool
    self.args = args

  def __str__(self):
    s = "CommandInfo:\n"
    s += "  Tool:\n"
    s += "    " + self.tool + "\n"
    s += "  Args:\n"
    for x in self.args:
      s += "    " + x + "\n"
    return s


def parse_flag_groups(args, custom_flag_group=None):
  """Returns a list of flag groups based on the given args.

  An arg group consists of one-arg flags, two-arg groups, or positional args.

  Positional arguments (for example `a.out`) are returned as strings in the
    list.
  One-arg groups consist of a flag with no argument (for example, `--verbose`),
    and are returned as a tuple of size one in the list.
  Two-arg groups consist of a flag with a single argument (for example,
    `--file bar.txt` or `--mode=verbose`),
    and are returned as a tuple of size two in the list.

  Also accepts an optional function `custom_flag_group` to determine if a
  single arg comprises a group. (custom_flag_group(x) should return a flag
  group abiding by the above convention, or None to use non-custom logic.
  This may be required to accurately parse arg groups. For example, `-a b` may
  be either a one-arg group `-a` followed by a positonal group `b`, or a two-arg
  group `-a b`.
  """
  flag_groups = []

  i = 0
  while i < len(args):
    if custom_flag_group:
      g = custom_flag_group(args[i])
      if g is not None:
        flag_groups += [g]
        i += 1
        continue

    g = one_arg_group(args[i])
    if g is not None:
      flag_groups += [g]
      i += 1
      continue

    # Look for a two-arg group if there are at least 2 elements left.
    if i < len(args) - 1:
      g = two_arg_group(args[i], args[i + 1])
      if g is not None:
        flag_groups += [g]
        i += 2
        continue

    # Not a recognized one arg group or two arg group.
    if args[i].startswith("-"):
      flag_groups += [(args[i])]
    else:
      flag_groups += [args[i]]
    i += 1

  return flag_groups


def remove_hyphens(x):
  """Returns the given string with leading '--' or '-' removed."""
  if x.startswith("--"):
    return x[2:]
  elif x.startswith("-"):
    return x[1:]
  else:
    return x


def two_arg_group(a, b):
  """Determines whether two consecutive args belong to a single flag group.

  Two arguments belong to a single flag group if the first arg contains
  a hyphen and the second does not. For example: `-foo bar` is a flag,
  but `foo bar` and `--foo --bar` are not.

  Returns:
    A tuple of the two args without hyphens if they belong to a single
    flag, or None if they do not.
  """
  if a.startswith("-") and (not b.startswith("-")):
    return (remove_hyphens(a), b)
  else:
    return None


def one_arg_group(x):
  """Determines whether an arg comprises a complete flag group.

  An argument comprises a single flag group if it is of the form of
  `-key=value` or `--key=value`.

  Returns:
    A tuple of `(key, value)` of the flag group, if the arg comprises a
    complete flag group, or None if it does not.
  """
  tokens = x.split("=")
  if len(tokens) == 2:
    return (remove_hyphens(tokens[0]), tokens[1])
  else:
    return None


def is_flag_starts_with(prefix, x):
  if isinstance(x, tuple):
    return x[0].startswith(prefix)
  else:
    return x.startswith("--" + prefix) or x.startswith("-" + prefix)


def flag_repr(x):
  if isinstance(x, tuple):
    return f"-{x[0]} {x[1]}"
  else:
    return x


def expand_rsp(arglist):
  expanded_command = []
  for arg in arglist:
    if len(arg) > 4 and arg[-4:] == ".rsp":
      if arg[0] == "@":
        arg = arg[1:]
      with open(arg) as f:
        expanded_command.extend([f for l in f.readlines() for f in l.split()])
    else:
      expanded_command.append(arg)
  return expanded_command


def separate_includes(arglist):
  expanded_arglist = []
  for arg in arglist:
    if len(arg) > 2 and arg[:2] == "-I":
      expanded_arglist.append(arg[:2])
      expanded_arglist.append(arg[2:])
    else:
      expanded_arglist.append(arg)
  return expanded_arglist


def compare_args(args1, args2):
  arglist1 = collections.defaultdict(int)
  arglist2 = collections.defaultdict(int)
  for arg in args1:
    arglist1[arg] += 1
  for arg in args2:
    arglist2[arg] += 1

  right_diffs = []
  left_diffs = []
  for k, v in arglist1.items():
    if k not in arglist2 or arglist2[k] != v:
      if not check_args(k):
        right_diffs.append(k)
  for k, v in arglist2.items():
    if k not in arglist1 or arglist1[k] != v:
      if not check_args(k):
        left_diffs.append(k)

  return left_diffs, right_diffs


def check_args(arg):
  if len(arg) > 9 and "bazel-out" == arg[:9]:
    return True
  if len(arg) > 24 and "out/soong/.intermediates" == arg[:24]:
    return True
  return False


def extract_paths_from_action_args(args):
  paths = []
  other_args = []
  for arg in args:
    p = pathlib.Path(arg)
    if p.is_file():
      paths.append(p)
    else:
      other_args.append(arg)
  return paths, other_args


def sanitize_bazel_path(path):
  if path[:3] == "lib":
    path = path[3:]
  path = path.replace("_bp2build_cc_library_static", "")
  return path


def find_matching_path(path, other_paths):
  best = (0, None)
  for op in other_paths:
    # print(p1, p2)
    common = os.path.commonpath([path, op])
    similarity = len(common.split(os.sep)) if common else 0
    # print(similarity, common)
    if similarity > best[0]:
      best = (similarity, op)
  return best


def match_paths(bazel_paths, soong_paths):
  reversed_bazel_paths = [
      os.path.join(*reversed(os.path.normpath(p).split(os.sep)))
      for p in bazel_paths
  ]
  reversed_soong_paths = [
      os.path.join(*reversed(os.path.normpath(p).split(os.sep)))
      for p in soong_paths
  ]
  closest_path = {p: (0, None) for p in reversed_bazel_paths}
  for bp in reversed_bazel_paths:
    bp_soong_name = sanitize_bazel_path(bp)
    closest_path[bp] = find_matching_path(bp_soong_name, reversed_soong_paths)
  matched_paths = {}
  for p, cp in closest_path.items():
    if p != cp[1]:
      p1 = os.path.join(*reversed(p.split(os.sep)))
      p2 = os.path.join(
          *reversed(cp[1].split(os.sep))) if cp[1] is not None else None
      matched_paths[p1] = p2
  return matched_paths
