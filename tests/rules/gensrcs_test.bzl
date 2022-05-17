load("//build/bazel/rules:gensrcs.bzl", "gensrcs")
load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

INPUT_FILES = [
    "dummy1.txt",
    "dummy2.txt",
]

EXPECTED_OUTPUT_FILES = [
    "dummy1.out",
    "dummy2.out",
]

def _output_files_test_impl(ctx):
    env = analysistest.begin(ctx)

    target_under_test = analysistest.target_under_test(env)
    output_file_names = [file.basename for file in target_under_test[DefaultInfo].files.to_list()]
    asserts.equals(
        env,
        expected = EXPECTED_OUTPUT_FILES,
        actual = output_file_names
    )
    analysistest.end(env)
    # For some reason, using `analysistest.end(env) gives this error:
    # `rules with analysis_test=true must return an instance of AnalysisTestResultInfo` even though the function is executed
    # TODO: Use `analysistest.end(env)` instead.
    return [AnalysisTestResultInfo(
        success = (len(env.failures) == 0),
        message = "\n".join(env.failures),
    )]

output_files_test = analysistest.make(_output_files_test_impl)

def _test_output_files():
    gensrcs(
        name = "test_target",
        cmd = "cat $(IN) > $(OUT)",
        srcs = INPUT_FILES,
        output_extension = "out",
        tags = ["manual"], # make sure it's not built using `:all`
    )
    output_files_test(
        name = "output_files_test",
        target_under_test = ":test_target"
    )

def gensrcs_test_suite(name):
    _test_output_files()

    native.test_suite(
        name = name,
        tests = [
            ":output_files_test",
            # ...
        ],
    )
