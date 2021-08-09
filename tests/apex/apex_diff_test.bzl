load("@bazel_skylib//rules:diff_test.bzl", "diff_test")

def apex_diff_test(name, apex1, apex2, expected=None, **kwargs):
    """A test that compares the content list of two APEXes, determined by `deapexer`."""

    native.genrule(
        name = name + "_apex1_deapex",
        tools = [
            ":deapexer",
            ":debugfs",
        ],
        srcs = [apex1],
        outs = [name + ".apex1.txt"],
        cmd = "$(location :deapexer) --debugfs_path=$(location :debugfs) list $< > $@",
    )

    if expected == None:
        native.genrule(
            name = name + "_apex2_deapex",
            tools = [
                ":deapexer",
                ":debugfs",
            ],
            srcs = [apex2],
            outs = [name + ".apex2.txt"],
            cmd = "$(location :deapexer) --debugfs_path=$(location :debugfs) list $< > $@",
        )
        diff_test(
            name = name + "_content_diff_test",
            file1 = name + ".apex1.txt",
            file2 = name + ".apex2.txt",
        )
    else:
        diff_test(
            name = name + "_content_diff_test",
            file1 = name + ".apex1.txt",
            file2 = expected,
        )
