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
  """Returns a dict for an JSON event.
  Takes an event JSON object and returns a dict in the form of
  label:elapsed_time.
  """

  ret = dict()
  desc = event['description']

  # The event 'mixed_build.mixed_build' should be labeled as such.
  # 'mixed_build.event' should be 'event' since it's within the mixed_builds structure
  if desc == prefix:
    label = prefix
  else:
    # prefix.label1.label2 should return label1.label2
    label = event['description'].replace(prefix, '').replace(
        '.', '', 1) if len(prefix) > 0 else prefix
  ret[label] = event['real_time'] / 1000000000
  return ret


def name_to_prefix(event, prefixes):
  """Returns the proper prefix from a given event.
  E.g. mixed_build.analyze -> mixed_build.
  """

  desc = event['description']
  for prefix in prefixes:
    if desc is prefix:
      return prefix
    elif desc.startswith(prefix):
      return prefix.strip('.')

  return desc


def get_output_from_dict(key, event_dict):
  """Returns the proper output string for an event.
  Takes a dict (generated from the string_to_dict function) and
  returns an appropriately formatted output_string.
  """

  is_mixed_build = key == 'mixed_build'
  out_str = key + ':'
  time = 0
  if key == 'mixed_build':
    time = int(event_dict[key])

  for key, item in event_dict.items():
    out_str += f'\n\t{key}: {item}'
    time = time + int(item) if not is_mixed_build else time

  return out_str, time


def main():
  os.system('./parse_proto_output.sh')

  prefixes = ['mixed_build']
  json_file = sys.argv[1] if len(
      sys.argv) > 1 else '../../../out/beautify_proto.txt'
  if not os.path.exists(json_file):
    print('Please pass in a valid file.')
    return

  output = dict()
  with open(json_file) as f:
    build_output = json.load(f)

    events = build_output['events']
    for event in events:
      prefix = name_to_prefix(event, prefixes)
      tmp_dict = string_to_dict(event, prefix)
      output_dict = output[prefix] if prefix in output else dict()
      output_dict.update(tmp_dict)
      output[prefix] = output_dict

  total = 0
  formatted_output = ''
  for key, event_dict in output.items():
    output_str, tmp_total = get_output_from_dict(key, event_dict)
    formatted_output += '\n' + output_str
    total += tmp_total
  print(formatted_output)
  print('Total: ', total)


if __name__ == '__main__':
  main()
