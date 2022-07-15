load("//build/bazel/rules/cc:aidl_library.bzl", "cc_aidl_library")
load("//build/bazel/rules/aidl:library.bzl", "aidl_library")
load("//build/bazel/rules/cc:cc_library_static.bzl", "cc_library_static")

filegroup(
    name = "android_filegroup",
    srcs = glob(["aidl/android/**/*.aidl"]),
)

filegroup(
    name = "services_filegroup",
    srcs = glob(["aidl/services/*.aidl"]),
)

aidl_library(
    name = "foo_android_filegroup_aidl_library",
    srcs = [":android_filegroup"],
    include_dir = "aidl",
)

aidl_library(
    name = "foo_filegroup_services_aidl_library",
    srcs = [":services_filegroup"],  # without include_dir
)

cc_aidl_library(
    name = "foo_aidl_library",
    deps = [
        ":foo_android_filegroup_aidl_library",
        ":foo_filegroup_services_aidl_library",
    ],
)

cc_library_static(
    name = "foo",
    srcs = ["program.cpp"],
    # whole_archive_deps = [":foo_aidl_library"], use this if export_aidl_headers is set
    implementation_deps = [
        "//system/libbase:libbase_bp2build_cc_library_static",
    ],
    implementation_whole_archive_deps = [":foo_aidl_library"],
)
