#!/bin/bash -eu
# This script checks that running a build of "nothing" with and without
# RBC_PRODUCT_CONFIG=1 produces the same ninja files.
# It can be passed a list of products as command line arguments to run
# against those products, but will use a default list if no arguments are
# provided

if [[ $# -eq 0 ]]; then
    echo "Usage: $0 <product> [products...]" >&2
    exit 1
fi
for arg in $@; do
    if [[ ! "$arg" =~ ^([a-zA-Z0-9_]+)-([a-zA-Z0-9_]+)$ ]]; then
        echo "Invalid product name: $arg. Example: aosp_arm64-userdebug" >&2
        exit 1
    fi
done

if [[ ! -f build/bazel/ci/rbc_product_config.sh ]]; then
    echo "Must be run from android root" >&2
    exit 1
fi

# Verify that diff will return nonzero on different files
if diff -q <(echo "foo") <(echo "bar") >/dev/null 2>/dev/null; then
    echo "Diff does not return nonzero on different files" >&2
    exit 1
fi

mkdir -p out/rbc_ci

for arg in $@; do
    [[ "$arg" =~ ^([a-zA-Z0-9_]+)-([a-zA-Z0-9_]+)$ ]]
    TARGET_PRODUCT="${BASH_REMATCH[1]}"
    TARGET_BUILD_VARIANT="${BASH_REMATCH[2]}"
    build/soong/soong_ui.bash --make-mode RBC_PRODUCT_CONFIG=1 TARGET_PRODUCT=$TARGET_PRODUCT TARGET_BUILD_VARIANT=$TARGET_BUILD_VARIANT nothing
    cp out/soong/build.ninja out/rbc_ci/build.ninja.rbc
    cp out/build-${TARGET_PRODUCT}.ninja out/rbc_ci/build-product.ninja.rbc
    cp out/build-${TARGET_PRODUCT}-package.ninja out/rbc_ci/build-product-package.ninja.rbc
    build/soong/soong_ui.bash --make-mode RBC_NO_PRODUCT_GRAPH=1 DISABLE_ARTIFACT_PATH_REQUIREMENTS=t TARGET_PRODUCT=$TARGET_PRODUCT TARGET_BUILD_VARIANT=$TARGET_BUILD_VARIANT nothing
    echo "Diffing ninja files for product ${TARGET_PRODUCT}-${TARGET_BUILD_VARIANT}"
    diff -q out/soong/build.ninja out/rbc_ci/build.ninja.rbc
    diff -q out/build-${TARGET_PRODUCT}.ninja out/rbc_ci/build-product.ninja.rbc
    diff -q out/build-${TARGET_PRODUCT}-package.ninja out/rbc_ci/build-product-package.ninja.rbc
done
echo "Success!"
