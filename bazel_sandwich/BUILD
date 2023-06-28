load(":bazel_sandwich_imported_file.bzl", "bazel_sandwich_imported_file")

package(default_visibility = [
    "@//build/bazel:__subpackages__",
])

bazel_sandwich_imported_file(
    name = "system_staging_dir",
    file = "target/product/$(DeviceName)/system",
    implicit_deps = ["target/product/$(DeviceName)/obj/PACKAGING/systemimage_intermediates/staging_dir.stamp"],
)
