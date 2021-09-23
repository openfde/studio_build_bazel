#!/bin/bash -eux
# This script checks that running a build of "nothing" with and without
# RBC_PRODUCT_CONFIG=1 produces the same ninja files

if [ ! -f build/bazel/ci/rbc_product_config.sh ]; then
    echo "Must be run from android root"
    false
fi

mkdir -p out/rbc_product_config_ci_test

# Verify that diff will return nonzero on different files
echo "foo" > out/rbc_product_config_ci_test/testdiff1
echo "bar" > out/rbc_product_config_ci_test/testdiff2
if diff -q out/rbc_product_config_ci_test/testdiff1 out/rbc_product_config_ci_test/testdiff2; then
    false
fi

PRODUCTS=$(build/soong/soong_ui.bash --dumpvar-mode all_named_products)

for TARGET_PRODUCT in $PRODUCTS; do
    if [[ $TARGET_PRODUCT = mainline_sdk ||  $TARGET_PRODUCT = arm_v7_v8 ]]; then
        continue
    fi

    build/soong/soong_ui.bash --make-mode RBC_PRODUCT_CONFIG=1 TARGET_PRODUCT=$TARGET_PRODUCT TARGET_BUILD_VARIANT=userdebug nothing
    cp out/soong/build.ninja out/rbc_product_config_ci_test/build.ninja.rbc
    cp out/build-$TARGET_PRODUCT.ninja out/rbc_product_config_ci_test/build-product.ninja.rbc
    cp out/build-$TARGET_PRODUCT-package.ninja out/rbc_product_config_ci_test/build-product-package.ninja.rbc
    build/soong/soong_ui.bash --make-mode TARGET_PRODUCT=$TARGET_PRODUCT TARGET_BUILD_VARIANT=userdebug nothing
    echo "Diffing ninja files for product $TARGET_PRODUCT"
    diff -q out/soong/build.ninja out/rbc_product_config_ci_test/build.ninja.rbc
    diff -q out/build-$TARGET_PRODUCT.ninja out/rbc_product_config_ci_test/build-product.ninja.rbc
    diff -q out/build-$TARGET_PRODUCT-package.ninja out/rbc_product_config_ci_test/build-product-package.ninja.rbc
done
echo "Success!"
