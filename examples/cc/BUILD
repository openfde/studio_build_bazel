load("//build/bazel/rules/cc:aidl_library.bzl", "cc_aidl_library")
load("//build/bazel/rules/aidl:library.bzl", "aidl_library")
load("//build/bazel/rules/cc:cc_library_static.bzl", "cc_library_static")

filegroup(name = "filegroup_a", srcs = glob(["aidl/a/**/*.aidl"]))
filegroup(name = "filegroup_b", srcs = glob(["aidl/nested/service/**/*.aidl"]))
filegroup(name = "filegroup_unnamed", srcs = glob(["aidl/unnamed/**/*.aidl"]))

aidl_library(
    name = "foo_filegroup_a_aidl_library",
    srcs = [":filegroup_a"],
    include_dir = "aidl",
)

aidl_library(
    name = "foo_filegroup_b_aidl_library",
    srcs = [":filegroup_b"],
    include_dir = "aidl/nested",
)

aidl_library(
    name = "foo_filegroup_unnamed_aidl_library",
    srcs = [":filegroup_unnamed"],
)

cc_aidl_library(
    name = "foo_aidl_library",
    deps = [
        ":foo_filegroup_a_aidl_library",
        ":foo_filegroup_b_aidl_library",
        ":foo_filegroup_unnamed_aidl_library",
    ],
)

cc_library_static(
    name = "foo",
    srcs = ["program.cpp"],
    implementation_whole_archive_deps = [":foo_aidl_library"],
    # whole_archive_deps = [":foo_aidl_library"], use this if export_aidl_headers is set
    implementation_deps = [
        "//system/libbase:libbase_bp2build_cc_library_static",
    ],
)
