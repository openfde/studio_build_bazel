load("@bazel_skylib//rules:diff_test.bzl", "diff_test")

def capex_test(name, apex, **kwargs):
    """A test that verifies the apex is compressed to .capex and the .capex contains file "original_apex"."""

    native.genrule(
        name = name,
        tools = ["@bazel_tools//tools/zip:zipper"],
        srcs = [apex],
        outs = [name + ".capex.txt", name + ".capex.ok"],
        cmd = "apex_file=$$(basename $<) && capex_file=$${apex_file%.*}.capex && $(location @bazel_tools//tools/zip:zipper) v $$(dirname $<)/$${capex_file} | grep original_apex && if [ $$? -eq 0 ]; then touch $@; fi",
    )
