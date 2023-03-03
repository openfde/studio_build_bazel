load("//build/bazel/rules/apex:apex_aab.bzl", "apex_aab")
load("@bazel_skylib//rules:diff_test.bzl", "diff_test")

modules = [
    "//build/bazel/examples/apex/minimal:build.bazel.examples.apex.minimal",
    "//frameworks/av/apex:com.android.media.swcodec",
    "//packages/modules/NeuralNetworks/apex:com.android.neuralnetworks",
    "//packages/modules/adb/apex:com.android.adbd",
    "//system/timezone/apex:com.android.tzdata",
]

name_label_map = {module[module.index(":") + 1:]: module for module in modules}

[
    (
        apex_aab(
            name = "%s_apex_aab" % name,
            mainline_module = label,
        ),
        genrule(
            name = "%s_apks_for_testing" % name,
            srcs = ["%s_apex_aab" % name],
            outs = ["%s.apks" % name],
            cmd = "$(location //prebuilts/bundletool) build-apks --bundle $(location %s_apex_aab) --output $@" % name,
            tools = ["//prebuilts/bundletool"],
        ),
    )
    for name, label in name_label_map.items()
]

filegroup(
    name = "mainline_modules",
    srcs = ["%s_apex_aab" % name for name, label in name_label_map.items()],
)

genrule(
    name = "adbd_aab_zipinfo",
    srcs = ["com.android.adbd_apex_aab"],
    outs = ["adbd_aab_zipinfo.actual"],
    cmd = "zipinfo -1 $< | sort > $@ ",
)

diff_test(
    name = "aab_filelist_diff_test",
    file1 = "adbd_aab_zipinfo.golden",
    file2 = "adbd_aab_zipinfo.actual",
)

genrule(
    name = "adbd_apks_zipinfo",
    srcs = ["com.android.adbd_apks_for_testing"],
    outs = ["adbd_apks_zipinfo.actual"],
    cmd = "zipinfo -1 $< | sort > $@ ",
)

diff_test(
    name = "apks_filelist_diff_test",
    file1 = "adbd_apks_zipinfo.golden",
    file2 = "adbd_apks_zipinfo.actual",
)
