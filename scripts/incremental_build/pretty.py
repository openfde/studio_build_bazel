#!/usr/bin/env python3
import argparse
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
import csv
import datetime
import io
import logging
import re
import statistics
import subprocess
import textwrap
from pathlib import Path
from typing import Callable

from typing.io import TextIO

import util


def normalize_rebuild(line: dict) -> dict:
  line['description'] = re.sub(r'^(rebuild)-[\d+](.*)$', '\\1\\2',
                               line.get('description'))
  return line


def groupby(xs: list[dict], keyfn: Callable[[dict], str]) -> dict[
  str, list[dict]]:
  grouped = {}
  for x in xs:
    k = keyfn(x)
    grouped.setdefault(k, []).append(x)
  return grouped


def write_table(out: TextIO, rows: list[list[str]]):
  for r in rows:
    for c in r:
      out.write(str(c) + ',')
    out.write('\n')
  return


def _get_build_types(xs: list[dict]) -> list[str]:
  build_types = []
  for x in xs:
    b = x.get('build_type')
    if b not in build_types:
      build_types.append(b)
  return build_types


def summarize_metrics(metrics: TextIO, summary: TextIO, prop: str = 'time'):
  """
  Args:
    metrics: csv detailed input, each row corresponding to a build
    summary: csv summarized output
    prop:
      property of interest to be compared across different
      build types and CUJs; only time-periods are expected
  """
  csv_lines = [normalize_rebuild(line) for line in csv.DictReader(metrics)]

  lines: list[dict] = []
  for line in csv_lines:
    if line.get("build_result") == "FAILED":
      logging.error(
          f"Skipping {line.get('description')}/{line.get('build_type')}")
    else:
      lines.append(line)

  build_types = _get_build_types(lines)
  headers = ["cuj", "targets"] + build_types
  rows: list[list[str]] = [headers]

  by_cuj = groupby(lines, lambda l: l.get("description"))
  for (cuj, cuj_rows) in by_cuj.items():
    by_targets = groupby(cuj_rows, lambda l: l.get("targets"))
    for (targets, target_rows) in by_targets.items():
      row = [cuj, targets]
      by_build_type = groupby(target_rows, lambda l: l.get("build_type"))
      for build_type in build_types:
        selected_lines = by_build_type.get(build_type)
        if not selected_lines:
          row.append('')
        else:
          vals = (x.get(prop) for x in selected_lines)
          vals = (x for x in vals if bool(x))
          vals = [util.period_to_seconds(x) for x in vals]
          if len(vals):
            cell = util.hhmmss(
                datetime.timedelta(seconds=statistics.median(vals)),
                decimal_precision=False)
          else:
            cell = None
          if len(selected_lines) > 1:
            cell = f'{cell}[N={len(selected_lines)}]'
          row.append(cell)
      rows.append(row)

  write_table(summary, rows)


def display_summarized_metrics(log_dir: Path):
  f = log_dir.joinpath(util.SUMMARY_TABLE)
  cmd = f'grep -v "WARMUP\\|rebuild\\|revert\\|delete" {f}' \
        f' | column -t -s,'
  output = subprocess.check_output(cmd, shell=True, text=True)
  logging.info(textwrap.dedent(f'''
  %s
  TIPS:
    To view condensed summary:
    %s
  '''), output, cmd)


if __name__ == '__main__':
  p = argparse.ArgumentParser()
  p.add_argument('metrics', help='metrics.csv file to parse')
  p.add_argument('-p', '--properties', default=['time'], nargs='*',
                 help='properties to extract, should be time period based')
  options = p.parse_args()
  for p in options.properties:
    with open(options.metrics, mode='rt') as mf:
      string = io.StringIO()
      summarize_metrics(mf, string, p)
      output = subprocess.check_output(
          f'echo "{string.getvalue()}"  | grep -v "rebuild" | column -t -s,',
          shell=True, text=True)
      print(f'{"=" * 32} {p} {"=" * 32}')
      print(output)
