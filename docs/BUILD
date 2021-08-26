load("//build/bazel_common_rules/dist:dist.bzl", "copy_to_dist_dir")

filegroup(
    name = "docs",
    srcs = [
        "//build/bazel/rules/apex:docs",
    ],
)

# Run:
#   tools/bazel run //build/bazel/docs:dist_docs --package_path=out/soong/workspace -- --dist_dir=$DIST_DIR
copy_to_dist_dir(
    name = "dist_docs",
    data = [":docs"],
)
