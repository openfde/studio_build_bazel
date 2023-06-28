load(":bazel_sandwich_imported_file.bzl", "bazel_sandwich_imported_file")

package(default_visibility = [
    "@//build/bazel:__subpackages__",
])

bazel_sandwich_imported_file(
    name = "system.zip",
    file = "target/product/emulator_x86_64/obj/PACKAGING/systemimage_intermediates/system.zip",
)
