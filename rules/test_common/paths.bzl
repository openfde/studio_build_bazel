load("@bazel_skylib//lib:paths.bzl", "paths")

def get_out_dir_based_path(ctx, path):
    return paths.join(ctx.bin_dir.path, ctx.label.package, path)

def get_package_dir_based_path(ctx, path):
    return paths.join(ctx.label.package, path)
