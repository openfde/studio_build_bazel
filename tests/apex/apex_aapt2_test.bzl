load("@bazel_skylib//rules:diff_test.bzl", "diff_test")

def apex_package_name_test(name, apex, expected_package_name):
    """Compare the actual package name of an apex using aapt2."""
    native.genrule(
        name = name + "_actual_package_name",
        tools = ["//prebuilts/sdk/tools:linux/bin/aapt2"],
        srcs = [apex],
        outs = [name + "_actual_package_name.txt"],
        cmd = "$(location //prebuilts/sdk/tools:linux/bin/aapt2) dump packagename $< > $@",
        tags = ["manual"],
    )

    native.genrule(
        name = name + "_expected_package_name",
        outs = [name + "expected_package_name.txt"],
        cmd = "echo " + expected_package_name + " > $@",
        tags = ["manual"],
    )

    diff_test(
        name = name,
        file1 = name + "_actual_package_name",
        file2 = name + "_expected_package_name",
    )
