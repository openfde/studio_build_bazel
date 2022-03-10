load("//build/bazel/rules/cc:cc_api_contribution.bzl", "cc_api_contribution")
load("//build/bazel/rules/cc:cc_api_surface.bzl", "cc_api_surface")

cc_api_contribution(
  name="liblog",
  symbol_file="liblog.map.txt",
  headers = glob(["*.h"]),
  first_version="29",
)

cc_api_surface(
  name="ndk",
  contributions = [
    ":liblog",
  ],
)
