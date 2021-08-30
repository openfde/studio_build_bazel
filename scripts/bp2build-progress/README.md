# bp2build progress graphs

This directory contains tools to generate .png graphs of the bp2build conversion
progress, for any module.

## Prerequsites

* `/usr/bin/dot`

## Steps:

1. Choose a top level Soong module to convert. For this example, we are using `adbd`.
1. Generate queryview workspace:
   1. `m queryview`
1. Generate the dotfile of the module's deps using queryview, filtering module types if necessary

    ```
    bazel query --config=queryview \
    'let d = deps(//packages/modules/adb:adbd--android_arm_armv7-a-neon) in $d - kind(.*prebuilt.*, $d) - kind(.*license.*, $d) - kind(.*_defaults, $d)' \
        --output=graph > graph.in
    ```

1. Generate list of converted modules

    ```
    b query @soong_injection//module_name_to_label:all --output=label | cut -d ':' -f2 > build/bazel/scripts/bp2build_progress/converted.txt
    ```

1. Run a post-processing script that operates on converted.txt and graph.in to color the graphviz dot file.

    ```
    b build //build/bazel/scripts/bp2build-progress:pngs
    ```
