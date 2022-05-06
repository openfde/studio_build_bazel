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

#from absl import flags
from typing import Dict


#FLAGS = flags.FLAGS

#flags.DEFINE_string(
#    'metrics_file', "../../../out/soong_build_metrics.pb",
#    'Path for the metrics file.')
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

def _add_subdicts_to_output(output, event):
  """Adds nested events to a dict as appropriate.

  Nested events will receive their own nested dicts inside the passed dict, e.g.:
  'event.alpha.bravo = 2' -> ['event']['alpha]['bravo] = 2
  """
  sub_events = event['description'].split('.')
  last_dict = None
  last_parent_dict = output

  for sub_event in sub_events:
    last_dict = last_parent_dict[sub_event] if sub_event in last_parent_dict else dict()
    last_parent_dict[sub_event] = last_dict
    last_parent_dict = last_dict

  last_dict[sub_events[-1]] = event['real_time'] / 1_000_000_000

def _get_formatted_output(event, cumulative_output, base_str):
  """Returns the output string relevant for the given event.
  The base string should reflect the current depth as this is intended to be
  called recursively for sub-directories
  """
  for key, item in event.items():
    if type(item) is dict:
      cumulative_output.append(f'\n{base_str}{key}:')
      _get_formatted_output(item, cumulative_output, base_str+'\t')
    else:
      cumulative_output.append(f'\n{base_str}{key}: {item}')

def main():
  metrics_file = '../../../out/soong_build_metrics.pb'#FLAGS.metrics_file
  if not os.path.exists(metrics_file):
    raise Exception('out/soong_build_metrics.pb not found. Did you run a build?')

  json_out = subprocess.check_output(['printproto --proto2 --raw_protocol_buffer --json --json_accuracy_loss_reaction=ignore --message=soong_build_metrics.SoongBuildMetrics --multiline --proto=../../soong/ui/metrics/metrics_proto/metrics.proto '+ metrics_file
                                      ], shell=True)
  output = dict()
  build_output = json.loads(json_out)

  events = build_output['events']
  for event in events:
    _add_subdicts_to_output(output, event)

  total = 0

  formatted_output = []
  _get_formatted_output(output, formatted_output, '')
  for key, event_dict in output.items():
    total += event_dict[key]
  print(''.join(formatted_output))
  print('Total: ', total)


if __name__ == '__main__':
  main()
