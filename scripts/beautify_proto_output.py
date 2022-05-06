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
"""A tool to print human-readable metrics information regarding the last build.

It is assumed that this is run from bazel/scripts. By default, the consumed file
will be out/soong_build_metrics.pb. You may pass in a different file instead
using the build_metrics_file flag.
"""

import json
import os
import subprocess

from typing import Dict


def _json_event_to_dict(event, prefix) -> Dict[str, str]:
  """Returns a dict for a JSON event dict.

  Takes an event JSON object and returns a dict in the form of
  [label: elapsed_time].
  """

  ret = dict()
  desc = event['description']

  # The event 'mixed_build.mixed_build' should be labeled as such.
  # 'mixed_build.event' should be 'event' since it's within the mixed_build
  if desc == prefix:
    label = prefix
  else:
    # prefix.label1.label2 should return label1.label2
    label = desc[1 + len(prefix):] if len(prefix) else prefix
  ret[label] = event['real_time'] / 1_000_000_000
  return ret


def _event_name_to_prefix(event) -> str:
  """Returns the proper prefix from a given event.

  E.g. mixed_build.analyze -> mixed_build
  """

  desc = event['description']
  ind = desc.find('.')
  return desc[0:ind] if ind > 0 else desc


def _get_formatted_output(key, event_dict) -> str:
  """Returns the proper output string for an event.

  Takes a dict (generated from the string_to_dict function) and
  returns an appropriately formatted output_string containing the label
  and the elapsed time, in seconds.
  """

  out_str = key + ':'
  time = 0

  for key, item in event_dict.items():
    out_str += f'\n\t{key}: {item}'
    time = time + int(item) if key.find('.') < 0 else time

  return out_str+"\n"


def main():
  dirname = os.path.dirname('../../../')
  metrics_file = os.path.join(dirname, 'out/soong_build_metrics.pb')
  if not os.path.exists(metrics_file):
    raise Exception('out/soong_build_metrics.pb not found. Did you run a build?')
  json_out = subprocess.check_output(['printproto --proto2 --raw_protocol_buffer --json --json_accuracy_loss_reaction=ignore --message=soong_build_metrics.SoongBuildMetrics --multiline --proto=../../soong/ui/metrics/metrics_proto/metrics.proto '+ metrics_file
                                      ], shell=True)
  output = dict()
  build_output = json.loads(json_out)

  events = build_output['events']
  for event in events:
    prefix = _event_name_to_prefix(event)
    tmp_dict = _json_event_to_dict(event, prefix)
    output_dict = output[prefix] if prefix in output else dict()
    output_dict.update(tmp_dict)
    output[prefix] = output_dict

  total = 0
  formatted_output = ''
  for key, event_dict in output.items():
    output_str = _get_formatted_output(key, event_dict)
    formatted_output += output_str
    total += event_dict[key]
  print(formatted_output)
  print('Total: ', total)


if __name__ == '__main__':
  main()
