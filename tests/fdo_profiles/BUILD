load("//build/bazel/rules/cc:fdo_profile.bzl", "fdo_profile")

package(
    default_visibility = ["//visibility:public"],
)

fdo_profile(
    name = "foo_afdo",
    profile = "foo.afdo",
)

fdo_profile(
    name = "bar_afdo",
    profile = select({
        "//build/bazel/platforms/arch:arm": "bar.afdo",
        "//build/bazel/platforms/arch:arm64": "bar_arm64.afdo",
        "//conditions:default": None,
    }),
)
