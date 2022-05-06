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
"""A tool to print human-readable information taken from proto parsed output."""

import json
import os
import sys

def string_to_dict(event, prefix):
  ret = dict()
  desc = event['description']

  # The event 'mixed_build' should be labeled as such.
  # 'mixed_build.event' should be 'event' since it's within the mixed_builds structure
  print(desc)
  if desc == prefix:
    label = prefix
  else:
    label = event['description'].replace(prefix, '').replace('.', '', 1) if len(prefix) > 0 else prefix
  ret[label] = event['real_time']/1000000000
  return ret

def name_to_prefix(event, prefixes):
  desc = event['description']
  for prefix in prefixes:
    if desc is prefix:
      return prefix
    elif desc.startswith(prefix):
      return prefix.strip('.')

  return desc


def get_total_time_from_dict(event_dict):
  time = 0
  for item in event_dict.values():
    print(item)
    time += int(item)
  return time


def main():
  os.system('./parse_proto_output.sh')

  prefixes = ['mixed_build']
  json_file = sys.argv[1] if len(sys.argv) > 1 else '../../../out/beautify_proto.txt'
  output = dict()
  with open(json_file) as f:
    string = json.load(f)

    events = string['events']

    for event in events:
      prefix = name_to_prefix(event, prefixes)
      tmp_dict = string_to_dict(event, prefix)
      #output_list = output[prefix] if prefix in output else []
      #output_list.append(tmp_dict)
      output_dict = output[prefix] if prefix in output else dict()
      output_dict.update(tmp_dict)
      output[prefix] = output_dict


  total = 0
  for key in output.keys():
    event_dict = output[key]
    if key == 'mixed_build':
      total += int(event_dict['mixed_build'])
    else:
      total += get_total_time_from_dict(event_dict)

  print(output)
  print('Total: ', total)

if __name__ == '__main__':
  main()

