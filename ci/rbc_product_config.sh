#!/bin/bash -eux
# This script checks that running a build of "nothing" with and without
# RBC_PRODUCT_CONFIG=1 produces the same ninja files

if [ ! -f build/bazel/ci/rbc_product_config.sh ]; then
    echo "Must be run from android root" >&2
    exit 1
fi

mkdir -p out/rbc_ci

# Verify that diff will return nonzero on different files
echo "foo" > out/rbc_ci/testdiff1
echo "bar" > out/rbc_ci/testdiff2
if diff -q out/rbc_ci/testdiff1 out/rbc_ci/testdiff2; then
    exit 1
fi

# The following line could be used to get all products instead, but it's a lot (135 on aosp master)
# PRODUCTS=$(build/soong/soong_ui.bash --dumpvar-mode all_named_products)
PRODUCTS="aosp_arm64 aosp_cf_arm64_phone aosp_cf_x86_64_phone aosp_x86 aosp_x86_64 sdk sdk_arm64 sdk_x86 sdk_x86_64"

for TARGET_PRODUCT in $PRODUCTS; do
    build/soong/soong_ui.bash --make-mode RBC_PRODUCT_CONFIG=1 TARGET_PRODUCT=${TARGET_PRODUCT} TARGET_BUILD_VARIANT=userdebug nothing
    cp out/soong/build.ninja out/rbc_ci/build.ninja.rbc
    cp out/build-${TARGET_PRODUCT}.ninja out/rbc_ci/build-product.ninja.rbc
    cp out/build-${TARGET_PRODUCT}-package.ninja out/rbc_ci/build-product-package.ninja.rbc
    build/soong/soong_ui.bash --make-mode RBC_NO_PRODUCT_GRAPH=1 DISABLE_ARTIFACT_PATH_REQUIREMENTS=t TARGET_PRODUCT=${TARGET_PRODUCT} TARGET_BUILD_VARIANT=userdebug nothing
    echo "Diffing ninja files for product $TARGET_PRODUCT"
    diff -q out/soong/build.ninja out/rbc_ci/build.ninja.rbc
    diff -q out/build-${TARGET_PRODUCT}.ninja out/rbc_ci/build-product.ninja.rbc
    diff -q out/build-${TARGET_PRODUCT}-package.ninja out/rbc_ci/build-product-package.ninja.rbc
done
echo "Success!"
