# Bazel rules for Android Platform.

This directory contains Starlark extensions for building the Android Platform with Bazel.

## APEX

Run the following command with the `--//build/bazel/rules/apex:enable_apex=True` feature flag to build a miminal APEX example.

```
$ b build //build/bazel/examples/apex/minimal:build.bazel.examples.apex.minimal --//build/bazel/rules:enable_apex=True 
```

Verify the contents of the APEX with the command:

```
$ zipinfo bazel-bin/build/bazel/examples/apex/minimal/build.bazel.examples.apex.minimal.apex
```
