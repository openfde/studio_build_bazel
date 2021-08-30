# bp2build progress graphs

This directory contains tools to generate reports and .png graphs of the
bp2build conversion progress, for any module.

## Prerequsites

* `/usr/bin/dot`
* `/usr/bin/jq`

## Instructions:

```
b build //build/bazel/scripts/bp2build-progress:pngs
b build //build/bazel/scripts/bp2build-progress:reports
```
