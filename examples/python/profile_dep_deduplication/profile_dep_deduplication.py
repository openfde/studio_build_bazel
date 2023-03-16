import argparse
import os
import sys
import subprocess
import time
import dataclasses
import statistics
import build.bazel.examples.python.profile_dep_deduplication.metrics_pb2 as metrics_pb2

def get_top() -> str:
    path = '.'
    while not os.path.isfile(os.path.join(path, 'build/soong/soong_ui.bash')):
        if os.path.abspath(path) == '/':
            sys.exit('Could not find android source tree root.')
        path = os.path.join(path, '..')
    return os.path.abspath(path)

def checkout(branch):
    subprocess.check_call([
        'git',
        '-C',
        'build/blueprint',
        'checkout',
        branch
    ])


def print_statistical_summary(name, x):
    print(f'{name}: {x}')
    print(f'    mean: {statistics.mean(x)}')
    print(f'    median: {statistics.median(x)}')
    print(f'    stdev: {statistics.stdev(x)}')

def print_timings_summary(name, timings):
    print_statistical_summary(name + " total", [x.total for x in timings])
    print_statistical_summary(name + " deduplicate_order_only_deps", [x.deduplicate_order_only_deps for x in timings])
    print_statistical_summary(name + " write_files", [x.write_files for x in timings])
    print_statistical_summary(name + " ninja_size_bytes", [x.ninja_size_bytes for x in timings])

@dataclasses.dataclass
class TimingInfo:
    total: float = 0
    deduplicate_order_only_deps: float = 0
    write_files: float = 0
    ninja_size_bytes: int = 0


def build(debug = False):
    timings = TimingInfo()
    start_time = time.time()
    if not debug:
        subprocess.check_call(['touch', 'build/bazel/examples/python/profile_dep_deduplication/Android.bp'])
        subprocess.check_call([
            'build/soong/soong_ui.bash',
            '--make-mode',
            'nothing'
        ])
    timings.total = time.time() - start_time

    proto = metrics_pb2.SoongBuildMetrics()
    if debug:
        with open('build/bazel/examples/python/profile_dep_deduplication/soong_build_metrics.pb', 'rb') as f:
            proto.ParseFromString(f.read())
    else:
        with open('out/soong_build_metrics.pb', 'rb') as f:
            proto.ParseFromString(f.read())

    for event in proto.events:
        if event.description == "mixed_build.write_files.modules.extract_phonys" or event.description == "mixed_build.write_files.modules.deduplicate_order_only_deps":
            timings.deduplicate_order_only_deps = event.real_time / 1000000000
        elif event.description == "mixed_build.write_files":
            timings.write_files = event.real_time / 1000000000

    timings.ninja_size_bytes = os.path.getsize('out/soong/build.ninja')

    return timings



def main():
    os.chdir(get_top())

    parser = argparse.ArgumentParser()
    parser.add_argument('count', default=3, type=int)
    parser.add_argument('--debug', action='store_true')
    args = parser.parse_args()

    # This is to ensure a branch with that name exists before we start doing long builds
    checkout('simplify_extract_phonys')
    checkout('m/master')
    # throwaway the first build's result to ensure we're accurate
    build(args.debug)
    original_timings = [build(args.debug) for _ in range(args.count)]

    checkout('simplify_extract_phonys')
    # throwaway the first build's result to ensure we're accurate
    build(args.debug)
    simplified_timings = [build(args.debug) for _ in range(args.count)]

    print_timings_summary("original", original_timings)
    print_timings_summary("simplified", simplified_timings)


    checkout('m/master')


if __name__ == "__main__":
    main()
