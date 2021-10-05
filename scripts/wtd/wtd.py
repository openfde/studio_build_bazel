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

"""Provides useful diff information for ninja action graphs.

Usage:
  ./wtd.py [left_ninja_file] [left_output_file] [right_ninja_file] [right_output_file]

"""

import argparse
import os
import subprocess
import pathlib
import re

env_set_prefix_pattern = re.compile('^(( )*([^ =]+=[^ =]+)( )*)+(.*)$')

cd_rm_prefix_pattern = re.compile('^cd [^&]* &&( )+rm [^&]* && (.*)$')

comment_suffix_pattern = re.compile('(.*) # .*')

def is_src(x):
    return type(x) is not tuple and x.endswith(".cpp")

def process_includes(includes):
    # Drop genfiles directories; makes diffing easier.
    result = []
    for x in includes:
        if type(x) is tuple:
            if not x[1].startswith("bazel-out"):
                result += [x]
        else:
            result += [x]
    return result

def process_defines(defines):
    # Sort by variable
    defines_by_var = {}
    for x in defines:
        if type(x) is tuple:
            var_name = x[0][2:]
        else:
            var_name = x[2:]
        if var_name not in defines_by_var:
            defines_by_var[var_name] = []
        defines_by_var[var_name] += [x]

    result = []
    for k in sorted(defines_by_var):
        d = defines_by_var[k]
        if type(d) is list:
            for x in d:
                result += [x]
        else:
            result += [d]
    return result

def is_flag_starts_with(prefix, x):
    if type(x) is tuple:
        return x[0].startswith(prefix)
    else:
        return x.startswith("--" + prefix) or x.startswith("-" + prefix)

def flag_repr(x):
    if type(x) is tuple:
        return f'-{x[0]} {x[1]}'
    else:
        return x

class CommandInfo:
    """Contains information about an action commandline"""

    def __init__(self, tool, arg_groups):
        self.tool = tool
        self.arg_groups = arg_groups

    def __str__(self):
        s = "CommandInfo:\n"
        s += "  Tool:\n"
        s += "    " + self.tool + "\n"
        s += "  Arg_groups:\n"
        for x in self.arg_groups:
            s += "    " + flag_repr(x) + "\n"
        return s

class ClangCompileInfo(CommandInfo):
    """Contains information about a clang compile action commandline"""

    def __init__(self, tool, arg_groups):
        self.tool = tool
        self.arg_groups = arg_groups

        misc = []
        i_includes = []
        iquote_includes = []
        isystem_includes = []
        defines = []
        warnings = []
        file_flags = []
        for g in arg_groups:
            if is_flag_starts_with("D", g) or is_flag_starts_with("U", g):
                defines += [g]
            elif is_flag_starts_with("I", g):
                i_includes += [g]
            elif is_flag_starts_with("isystem", g):
                isystem_includes += [g]
            elif is_flag_starts_with("iquote", g):
                iquote_includes += [g]
            elif is_flag_starts_with("W", g) or is_flag_starts_with("w", g):
                warnings += [g]
            elif is_flag_starts_with("MF", g) or is_flag_starts_with("o", g) or is_src(g):
                file_flags += [g]
            else:
                misc += [g]
        self.misc_flags = sorted(misc, key=flag_repr)
        self.i_includes = process_includes(i_includes)
        self.iquote_includes = process_includes(iquote_includes)
        self.isystem_includes = process_includes(isystem_includes)
        self.defines = process_defines(defines)
        self.warnings = warnings
        self.file_flags = file_flags

    def str_for_field(self, field_name, values):
        s = "  " + field_name + ":\n"
        for x in values:
            s += "    " + flag_repr(x) + "\n"
        return s

    def __str__(self):
        s = "ClangCompileInfo:\n"
        s += self.str_for_field("Includes (-I)", self.i_includes)
        s += self.str_for_field("Includes (-iquote)", self.iquote_includes)
        s += self.str_for_field("Includes (-isystem)", self.isystem_includes)
        s += self.str_for_field("Defines", self.defines)
        s += self.str_for_field("Warnings", self.warnings)
        s += self.str_for_field("Files", self.file_flags)
        s += self.str_for_field("Misc", self.misc_flags)
        return s

def collect_command(ninja_tool, ninja_file, output_file):
    wd = os.getcwd()
    ninja_file_path = pathlib.Path(ninja_file)
    os.chdir(ninja_file_path.parent.absolute())
    result = subprocess.check_output([ninja_tool,
                                      '-f', ninja_file_path.name,
                                      '-t', 'commands',
                                      output_file]).decode("utf-8")
    os.chdir(wd)
    return result

def remove_hyphens(x):
    if x.startswith("--"):
        return x[2:]
    elif x.startswith("-"):
        return x[1:]
    else:
        return x

def two_arg_group(a, b):
    if a.startswith("-") and (not b.startswith("-")):
        return (remove_hyphens(a), b)
    else:
        return None

recognized_flags = ["-c"]

def one_arg_group(x):
    tokens = x.split('=')
    if len(tokens) == 2:
        return (remove_hyphens(tokens[0]), tokens[1])
    elif x.startswith("-I") and len(x) > 2:
        return ("I", x[2:])
    elif x in recognized_flags:
        return x
    else:
        return None

def rich_command_info(raw_command):
    cmd = raw_command.strip()
    # Remove things unrelated to the core command.
    m = env_set_prefix_pattern.fullmatch(cmd)
    if m is not None:
        cmd = m.group(5)
    m = cd_rm_prefix_pattern.fullmatch(cmd)
    if m is not None:
        cmd = m.group(2)
    m = comment_suffix_pattern.fullmatch(cmd)
    if m is not None:
        cmd = m.group(1)
    tokens = cmd.split()
    tool = tokens[0]
    arg_groups = []
    i = 1
    while i < len(tokens) - 1:
        ofg = one_arg_group(tokens[i])
        if ofg is not None:
            arg_groups += [ofg]
            i += 1
        elif (i < len(tokens) - 1) and (two_arg_group(tokens[i], tokens[i+1]) is not None):
            arg_groups += [two_arg_group(tokens[i], tokens[i+1])]
            i += 2
        else:
            arg_groups += [(tokens[i])]
            i += 1

    if tool.endswith("clang") or tool.endswith("clang++"):
        return ClangCompileInfo(tool=tool, arg_groups=arg_groups)
    else:
        return CommandInfo(tool=tool, arg_groups=arg_groups)

def main():
    parser = argparse.ArgumentParser(description="")
    parser.add_argument("mode", help = "mode: raw or rich")
    parser.add_argument("left_ninja_file", help = "")
    parser.add_argument("left_output_file", help = "")
    parser.add_argument("right_ninja_file", help = "")
    parser.add_argument("right_output_file", help = "")
    args = parser.parse_args()

    if args.mode not in ["raw", "rich"]:
        raise RuntimeError("unknown mode: %s" % args.mode)
    mode = args.mode

    ninja_tool = os.path.abspath('prebuilts/build-tools/linux-x86/bin/ninja')

    left_output = collect_command(ninja_tool, args.left_ninja_file, args.left_output_file)
    right_output = collect_command(ninja_tool, args.right_ninja_file, args.right_output_file)

    left_command = left_output.splitlines()[-1]
    right_command = right_output.splitlines()[-1]

    left_output = rich_command_info(left_command)
    right_output = rich_command_info(right_command)

    if mode == "raw":
        print(left_command)
        print("\n\n========\n\n")
        print(right_command)
    elif mode == "rich":
        print(left_output)
        print("\n\n========\n\n")
        print(right_output)
    else:
        raise RuntimeError("unknown mode: %s" % mode)

if __name__ == '__main__':
   main()
