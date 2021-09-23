#!/bin/bash -eu
# This script checks that running a build of "nothing" with and without
# RBC_PRODUCT_CONFIG=1 produces the same ninja files.
# It must be passed a list of products as command line arguments to run
# against. The script will exit upon finding the first failing product,
# unless the --keep-going flag is provided.

function die() {
    format=$1
    shift
    printf "$format\n" $@ >&2
    exit 1
}

keep_going=false
if [[ $# -gt 0 && $1 = "--keep-going" ]]; then
    keep_going=true
    shift
fi

(($#>0)) || die "Usage: $0 [--keep-going] <product> [products...]"
for arg in $@; do
    if [[ ! "$arg" =~ ^([a-zA-Z0-9_]+)-([a-zA-Z0-9_]+)$ ]]; then
        die "Invalid product name: $arg. Example: aosp_arm64-userdebug"
    fi
done

if [[ ! -f build/bazel/ci/rbc_product_config.sh ]]; then
    die "Must be run from android root"
fi

# Verify that diff will return nonzero on different files
if diff -q <(echo "foo") <(echo "bar") >/dev/null 2>/dev/null; then
    die "Diff does not return nonzero on different files"
fi

mkdir -p out/rbc_ci

failed_products=""

for arg in $@; do
    [[ "$arg" =~ ^([a-zA-Z0-9_]+)-([a-zA-Z0-9_]+)$ ]]
    TARGET_PRODUCT="${BASH_REMATCH[1]}"
    TARGET_BUILD_VARIANT="${BASH_REMATCH[2]}"
    build/soong/soong_ui.bash --make-mode \
        RBC_PRODUCT_CONFIG=1 \
        TARGET_PRODUCT=$TARGET_PRODUCT \
        TARGET_BUILD_VARIANT=$TARGET_BUILD_VARIANT \
        nothing
    cp out/soong/build.ninja out/rbc_ci/build.ninja.rbc
    cp out/build-${TARGET_PRODUCT}.ninja out/rbc_ci/build-product.ninja.rbc
    cp out/build-${TARGET_PRODUCT}-package.ninja out/rbc_ci/build-product-package.ninja.rbc
    build/soong/soong_ui.bash --make-mode \
        RBC_NO_PRODUCT_GRAPH=1 \
        DISABLE_ARTIFACT_PATH_REQUIREMENTS=t \
        TARGET_PRODUCT=$TARGET_PRODUCT \
        TARGET_BUILD_VARIANT=$TARGET_BUILD_VARIANT \
        nothing
    if  ! diff -q out/soong/build.ninja out/rbc_ci/build.ninja.rbc || \
        ! diff -q out/build-${TARGET_PRODUCT}.ninja out/rbc_ci/build-product.ninja.rbc || \
        ! diff -q out/build-${TARGET_PRODUCT}-package.ninja out/rbc_ci/build-product-package.ninja.rbc; then
        failed_products+=" $TARGET_PRODUCT-$TARGET_BUILD_VARIANT"
        if [[ "$keep_going" = false ]]; then
            break
        fi
    fi
done

if [[ "$failed_products" != "" ]]; then
    die "These products had different ninja files before/after RBC conversion:$failed_products"
else
    echo "Success!"
fi
