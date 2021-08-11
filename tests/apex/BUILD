load(":apex_diff_test.bzl", "apex_diff_test")

filegroup(
    name = "soong_built_apexes",
    srcs = [
        "@make_injection//:target/product/generic/system/apex/com.android.tzdata.apex",
        "@make_injection//:target/product/generic/system/apex/com.android.adbd.capex",
        "@make_injection//:target/product/generic/system/apex/com.android.runtime.apex",
    ]
)

filegroup(
    name = "bazel_built_apexes",
    srcs = [
        "//system/timezone/apex:com.android.tzdata",
    ]
)

apex_diff_test(
    name = "com.android.tzdata",
    apex1 = "@make_injection//:target/product/generic/system/apex/com.android.tzdata.apex",
    apex2 = "//system/timezone/apex:com.android.tzdata",
)
