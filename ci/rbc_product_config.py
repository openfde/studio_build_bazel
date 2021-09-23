#!/usr/bin/env python3

import os
import re
import shutil
import subprocess
import sys
import textwrap
from argparse import ArgumentParser

_PRODUCT_REGEX = re.compile(r'([a-zA-Z_][a-zA-Z0-9_]*)-(user|userdebug|eng)')


class RbcException(Exception):
    '''Marker exception type that indicates we want the script to exit.'''
    pass


def get_top() -> str:
    path = '.'
    while not os.path.isfile(os.path.join(path, 'build/bazel/ci/rbc_product_config.py')):
        if os.path.abspath(path) == '/':
            raise RbcException('Could not find android source tree root.')
        path = os.path.join(path, '..')
    return os.path.abspath(path)


def has_diff(file1: str, file2: str) -> bool:
    if os.path.getsize(file1) != os.path.getsize(file2):
        return True

    CHUNK_SIZE = 10 * 1024 * 1024
    with open(file1, 'rb') as f1, open(file2, 'rb') as f2:
        while True:
            bytes1 = f1.read(CHUNK_SIZE)
            if not bytes1:
                return False
            bytes2 = f2.read(len(bytes1))
            while len(bytes2) < len(bytes1):
                bytes2 += f2.read(len(bytes1) - len(bytes2))

            if bytes1 != bytes2:
                return True


def test_product(target_product: str, target_build_variant: str, quiet: bool = False) -> bool:
    ninja_files = [
        'soong/build.ninja',
        f'build-{target_product}.ninja',
        f'build-{target_product}-package.ninja'
    ]
    top = get_top()
    soong_ui = os.path.join(top, 'build/soong/soong_ui.bash')
    out_dir = os.path.join(top, os.environ.get('OUT_DIR', 'out'))
    temp_dir = os.path.join(out_dir, 'rbc_ci')
    try:
        os.makedirs(temp_dir)
    except:
        # folders probably already exist
        pass

    result = subprocess.run([
        soong_ui,
        '--make-mode',
        'RBC_PRODUCT_CONFIG=1',
        'TARGET_PRODUCT=' + target_product,
        'TARGET_BUILD_VARIANT=' + target_build_variant,
        'nothing'
    ], capture_output=quiet)
    if result.returncode != 0:
        return False

    for file in ninja_files:
        shutil.copyfile(
            os.path.join(out_dir, file),
            os.path.join(temp_dir, f'{file.replace("/", "_")}'))

    result = subprocess.run([
        soong_ui,
        '--make-mode',
        'RBC_NO_PRODUCT_GRAPH=1',
        'DISABLE_ARTIFACT_PATH_REQUIREMENTS=t',
        'TARGET_PRODUCT=' + target_product,
        'TARGET_BUILD_VARIANT=' + target_build_variant,
        'nothing'
    ], capture_output=quiet)
    if result.returncode != 0:
        return False

    for file in ninja_files:
        if has_diff(
            os.path.join(out_dir, file),
            os.path.join(temp_dir, f'{file.replace("/", "_")}')):
            return False
    return True

def main():
    parser = ArgumentParser(description=
        "Compares the ninja files of a product build with/without RBC-based product configuration.")
    parser.add_argument('-k', '--keep-going', action='store_true',
        help='keep testing later products even if an earlier product fails')
    parser.add_argument('-q', '--quiet', action='store_true',
        help='only show a final failure report, with no output on success')
    parser.add_argument('products', nargs='+',
        help='list of products to test. Example: aosp_arm64-userdebug')
    args = parser.parse_args()

    products = []
    for product in args.products:
        match = _PRODUCT_REGEX.fullmatch(product)
        if not match:
            raise RbcException(f'Invalid product name: {product}. Example: aosp_arm64-userdebug')
        products.append([match.group(1), match.group(2)])

    failed_products = []
    for product in products:
        if not test_product(product[0], product[1], args.quiet):
            failed_products.append('-'.join(product))
            if not args.keep_going:
                break

    if failed_products:
        repro_flags = ' --keep-going' if args.keep_going else ''
        raise RbcException(textwrap.dedent(f'''\
            Some products produced different ninja files with/without RBC product configuration. Reproduce with:
            build/bazel/ci/rbc_product_config.py{repro_flags} {' '.join(failed_products)}\
            '''))
    elif not args.quiet:
        print('Success!')


if __name__ == "__main__":
    try:
        main()
    except RbcException as e:
        sys.exit(str(e))
