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
import argparse
import csv
import datetime
import logging
import re
import subprocess
import textwrap
from pathlib import Path

from typing.io import TextIO

import plot_metrics
import util
from plot_metrics import Aggregation
from plot_metrics import Row


# note we are modify the row in-place and not making a copy
def _normalize_rebuild(row: Row) -> Row:
  row['description'] = re.sub(r'^(rebuild)-[\d+](.*)$', '\\1\\2',
                              row.get('description'))
  return row


def _build_types(rows: list[Row]) -> list[str]:
  return list(dict.fromkeys(r.get('build_type') for r in rows).keys())


def _write_table(lines: list[list[str]]) -> str:
  def join_cells(line: list[str]) -> str:
    return ','.join(str(cell) for cell in line)

  return '\n'.join(join_cells(line) for line in lines)


def _aggregate(prop: str, rows: list[Row], agg: Aggregation) -> str:
  """
  compute median
  :return formatted median values
  """
  if not rows:
    return ''
  vals = [x.get(prop) for x in rows]
  vals = [x for x in vals if bool(x)]
  if len(vals) == 0:
    return ''

  isnum = sum(1 for x in vals if x.isnumeric()) == len(vals)
  if isnum:
    vals = [int(x) for x in vals]
    cell = f'{(agg.fn(vals)):.0f}'
  else:
    vals = [util.period_to_seconds(x) for x in vals]
    cell = util.hhmmss(datetime.timedelta(seconds=agg.fn(vals)))

  if len(vals) > 1:
    cell = f'{cell}[N={len(vals)}]'
  return cell


def summarize(metrics: TextIO, regex: str, agg: Aggregation) -> dict[
  str, str]:
  """
  Args:
    metrics: csv detailed input, each row corresponding to a build
    regex: regex matching properties to be summarized
    agg: aggregation to use
  """
  reader: csv.DictReader = csv.DictReader(metrics)

  # get all matching properties
  p = re.compile(regex)
  properties = [f for f in reader.fieldnames if p.search(f)]
  if len(properties) == 0:
    logging.error('no matching properties found')
    return {}

  all_rows: list[Row] = [_normalize_rebuild(row) for row in reader if
                         plot_metrics.acceptable(row)]
  build_types: list[str] = _build_types(all_rows)
  by_cuj: dict[str, list[Row]] = util.groupby(all_rows,
                                              lambda l: l.get("description"))

  def extract_lines_for_cuj(prop, cuj, cuj_rows) -> list[list[str]]:
    by_targets = util.groupby(cuj_rows, lambda l: l.get("targets"))
    lines = []
    for targets, target_rows in by_targets.items():
      by_build_type = util.groupby(target_rows, lambda l: l.get("build_type"))
      vals = [_aggregate(prop, by_build_type.get(build_type), agg) for
              build_type in build_types]
      lines.append([cuj, targets, *vals])
    return lines

  def tabulate(prop) -> str:
    headers = ["cuj", "targets"] + build_types
    lines: list[list[str]] = [headers]
    for cuj, cuj_rows in by_cuj.items():
      lines.extend(extract_lines_for_cuj(prop, cuj, cuj_rows))
    return _write_table(lines)

  return {prop: tabulate(prop) for prop in properties}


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
    --OR--
    pretty.sh {log_dir.joinpath(util.METRICS_TABLE)}
  '''), output, cmd)


def main():
  p = argparse.ArgumentParser()
  p.add_argument(
    '-p', '--properties',
    default='^time$',
    nargs='?',
    help='regex to select properties')
  p.add_argument(
    'metrics',
    nargs='?',
    default=util.get_default_log_dir().joinpath(util.METRICS_TABLE),
    help='metrics.csv file to parse')
  p.add_argument(
    '--csv',
    action='store_true')
  p.add_argument(
    '--format', nargs='?', default='svg',
    help='output format, e.g. png, svg, etc, defaults to %(default)s'
  )
  p.add_argument(
    '--statistic', nargs='?',
    type=lambda arg: Aggregation[arg],
    default=Aggregation.MEDIAN,
    help=f'Defaults to {Aggregation.MEDIAN.name}. '
         f'Choose from {[a.name for a in Aggregation]}')
  options = p.parse_args()
  input_file = Path(options.metrics)
  aggregation: Aggregation = options.statistic
  if input_file.exists() and input_file.is_dir():
    input_file = input_file.joinpath(util.METRICS_TABLE)
  if not input_file.exists():
    raise RuntimeError(f'{input_file} does not exit')
  with open(input_file, mode='rt') as mf:
    for prop, s in summarize(mf, options.properties, aggregation).items():
      logging.info('Displaying %s(%s)', aggregation.name, prop)
      if options.csv:
        logging.info(s)
      else:
        plot_metrics.plot(
          summary_csv_data=s,
          output=input_file.parent.joinpath('plots').joinpath(
            f'{prop}-{aggregation.name}.{options.format}'))
        p = subprocess.run(
          f'echo "{s}"  | grep -v "rebuild" | column -t -s,',
          shell=True, text=True, check=True, capture_output=True)
        logging.info('\n%s', p.stdout)
        if p.returncode:
          logging.error(p.stderr)


if __name__ == '__main__':
  logging.root.setLevel(logging.INFO)
  main()
