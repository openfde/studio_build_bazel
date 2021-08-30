MODULES = [
    "adbd",
    "com.android.adbd",
    "com.android.tzdata",
    "com.android.runtime",
    "com.android.neuralnetworks",
    "com.android.resolv",
]

[genrule(
    name = "%s_deps" % module,
    tools = [":query.sh"] + glob(["*.jq"]),
    srcs = ["@make_injection//:soong/module-graph.json"],
    cmd = "$(execpath query.sh) fullTransitiveDeps $< %s > $@" % module,
    outs  = ["%s_deps.json" % module],
    visibility = ["//build/bazel/scripts/bp2build-progress:__subpackages__"],
    tags = ["manual"],
) for module in MODULES]
