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
"""
A tool to plot Android.bp and generated BUILD.bazel file size histograms.
This tool assumes `gnuplot` availability.
"""
import argparse
import csv
import functools
import math
import os
import subprocess
import sys
from collections.abc import Iterable
from collections.abc import Mapping
from pathlib import Path
from string import Template
from typing import Callable
from typing import TypeVar

from incremental_build.util import get_out_dir
from incremental_build.util import get_top_dir

N = TypeVar('N', int, float)


def two_significat_digits(n: N, go_ceil: bool) -> float:
  if n == 0:
    return 0.
  multiplier = 1.
  while n < 100:
    multiplier /= 10
    n *= 10
  while n > 999:
    multiplier *= 10.
    n /= 10.
  n = math.ceil(n) if go_ceil else math.floor(n)
  return n * multiplier


def histogram(
    nums: Iterable[N],
    bucket_count: int
) -> tuple[list[int], list[float]]:
  """
  assigns `nums` into the`bucket_count` buckets
  :param nums: the input data for the histogram
  :param bucket_count: the number of buckets to use
  :return: frequency by bucket and `bucket_count + 1` "tick" values,
  i.e. the equispaced ticks
  """
  frequencies = [0] * bucket_count
  min_num = two_significat_digits(min(nums), go_ceil=False)
  max_num = two_significat_digits(max(nums), go_ceil=True)
  b_width = two_significat_digits((max_num - min_num) / bucket_count,
                                  go_ceil=True)
  if b_width == 0.:
    b_width = 1.
  for n in nums:
    bucket = int((n - min_num) / b_width)
    if bucket == bucket_count:
      bucket -= 1
    frequencies[bucket] += 1
  ticks = [min_num + i * b_width for i in range(bucket_count + 1)]

  return frequencies, ticks


_SECTION_1 = '''
$$data << EOD
$histo_csv
EOD

set datafile separator ','
set terminal $term size 1080, 480
set termoption noenhanced
set output '$histo_plot'
set style fill solid 0.6

set lmargin 8
set grid ytics

set xrange[$xrange]
set format x "%'.5g"
plot_cmd="plot $$data using 1:2 with boxes"
title="'$N buckets (width=$width)'"
'''

_SECTION_2 = f'''
set xtics nomirror
set xlabel "$dir/**/$xlabel (bytes)"
set ylabel "frequency"
'''

_PLOT_TEMPLATE = Template(f'''
{_SECTION_1}
set yrange[$yrange]
{_SECTION_2}
@plot_cmd title @title
''')

_MULTIPLOT_TEMPLATE = Template(f'''
{_SECTION_1}
set multiplot layout 2,1

set yrange[$yrange1]
unset xtics
set border 14
@plot_cmd title @title

set yrange[$yrange2]
set border 11
{_SECTION_2}
@plot_cmd notitle
''')


def plot(xlabel: str, where: Path, freqs: list[int], ticks: list[float]):
  maxf = max(freqs)
  minf = min(freqs)
  tail_maxf = max(freqs[1:]) if len(freqs) > 1 else 0
  xrange = (ticks[0], ticks[-1])

  def s(pair: tuple[float, float]) -> str:
    return f'{pair[0]}:{pair[1]}'

  d = perf_dir()
  os.makedirs(d, exist_ok=True)

  gnuplot_file = d.joinpath(f'{xlabel}.gnuplot')
  term = 'svg'
  histo_plot = d.joinpath(f'{xlabel}.{term}')
  params = {
      'N': len(ticks) - 1,
      'width': f'{ticks[1] - ticks[0]:.5g}',
      'xrange': s(xrange),
      'xlabel': xlabel,
      'term': term,
      'histo_plot': histo_plot,
      'histo_csv': to_csv(freqs, ticks),
      'dir': where.relative_to(get_top_dir())
  }
  yrange = (max(0, minf - 1), maxf + 1)
  with open(gnuplot_file, mode='w+t') as gp:
    if tail_maxf != 0 and maxf > 10 * tail_maxf:
      yrange2 = (yrange[0], tail_maxf + 1)
      spread = yrange2[1] - yrange2[0]
      yrange1 = (maxf - spread // 2, maxf + (spread + 1) // 2)
      gnuplot_script = _MULTIPLOT_TEMPLATE.substitute(
          yrange1=s(yrange1),
          yrange2=s(yrange2),
          **params)
    else:
      gnuplot_script = _PLOT_TEMPLATE.substitute(
          yrange=s(yrange),
          **params)
    gp.write(gnuplot_script)
    gp.flush()
    subprocess.run(args=['gnuplot', gp.name], shell=False, check=True)
    print(f'See {histo_plot}')


def to_csv(freqs: list[int], ticks: list[float]) -> str:
  output = 'x,frequency\n'
  for i, freq in enumerate(freqs):
    midpoint = (ticks[i] + ticks[i + 1]) / 2
    output += f'{midpoint},{freq}\n'
  return output


def parse_sizes(output: str) -> Mapping[Path, int]:
  m = {Path(file): int(size) for size, file in
       (line.split(':', 1) for line in output.splitlines())}
  return m


def write_raw_data(
    xlabel: str,
    a: Mapping[Path, int | float],
    b: Callable[[Path], int] = None
):
  file = perf_dir().joinpath(f'{xlabel}.csv')
  with open(file, "wt") as f:
    w = csv.writer(f)
    if b is None:
      w.writerow(('value', 'file'))  # header
    else:
      w.writerow(('value', 'counterpart-value', 'file'))  # header
    for k, v in a.items():
      row = [v, k.relative_to(get_top_dir())]
      if b is not None:
        row.insert(1, b(k))
      w.writerow(row)
  cmd = f'head {file} | column -t -s,'
  print(cmd)
  subprocess.run(cmd, shell=True)


@functools.cache
def perf_dir() -> Path:
  return get_out_dir().joinpath('perf').resolve()


def main(where: Path, bucket_count: int):
  top = get_top_dir().resolve()
  out = get_out_dir().resolve()
  ws = out.joinpath('soong', 'workspace')
  in_ws = ws.joinpath(where.relative_to(top))
  if not in_ws.exists():
    sys.exit(f'{in_ws} does not exist.\nHave you run bp2build yet?')
  cmd = f'find {in_ws} -name BUILD.bazel ' \
        f'| xargs stat -L -c "%s:%n" | sort -n -r'
  print(f'Running {cmd}')
  bz2size = parse_sizes(
      subprocess.check_output(cmd, shell=True, text=True))

  ignore_out = f'-not -path "{out}" ' if out.is_relative_to(top) else ''
  cmd = f'find {where} -type f -name Android.bp {ignore_out}' \
        f'| xargs stat -L -c "%s:%n" | sort -n -r'
  print(f'Running {cmd}')
  bp2size = parse_sizes(
      subprocess.check_output(cmd, shell=True, text=True))

  def mirror_bz(bp: Path) -> Path:
    return ws.joinpath(bp.relative_to(top)).with_name('BUILD.bazel')

  def mirror_bp(bz: Path) -> Path:
    return top.joinpath(bz.relative_to(ws)).with_name('Android.bp')

  unconverted_bp2size = {k: v for k, v in bp2size.items() if
                         mirror_bz(k) not in bz2size}

  def x(bz: Path) -> float:
    bp = mirror_bp(bz)
    bp_size = bp2size.get(bp)
    return math.inf if bp_size is None else float(bz2size[bz]) / bp_size

  bz2size_ratio: dict[str, float] = {b: x(b) for b in bz2size.keys()}
  bz2size_ratio = {f: x for f, x in sorted(bz2size_ratio.items(),
                                           key=lambda pair: pair[1],
                                           reverse=True)
                   if x is not math.inf}

  for xlabel, dataset in {
      'Android.bp': bp2size,
      'BUILD.bazel': bz2size,
      'unconverted_Android.bp': unconverted_bp2size,
      'BUILD.bazel_Android.bp_ratio': bz2size_ratio
  }.items():
    if len(dataset) == 0:
      continue
    if xlabel == 'Android.bp':
      write_raw_data(xlabel, dataset,
                     lambda bp: bz2size.get(mirror_bz(bp)) or -1)
    elif xlabel == 'BUILD.bazel':
      write_raw_data(xlabel, dataset,
                     lambda bz: bp2size.get(mirror_bp(bz)) or -1)
    else:
      write_raw_data(xlabel, dataset)
    data, ticks = histogram(dataset.values(), min(bucket_count, len(dataset)))
    plot(xlabel, where, data, ticks)


if __name__ == "__main__":
  p = argparse.ArgumentParser()


  def valid_path(s: str) -> Path:
    as_is = Path(s).resolve()
    if as_is.is_relative_to(get_top_dir()):
      return as_is
    else:
      sys.exit(f'Directory "{as_is}" is not under "{get_top_dir()}".\n'
               f'Maybe you need to specify ANDROID_BUILD_TOP env var')


  p.add_argument('-n', '--buckets', type=int, default=20)
  p.add_argument('dir', type=valid_path, default=get_top_dir(), nargs='?')
  options = p.parse_args()
  main(options.dir, options.buckets)
