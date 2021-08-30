def generate_progress_graph(name):
    native.genrule(
        name = name +"_dot",
        srcs = ["modules/%s.in" % name],
        tools = ["//build/bazel/scripts/bp2build-progress:process-dot"],
        outs = [name + ".dot"],
        cmd = "$(location //build/bazel/scripts/bp2build-progress:process-dot) $< > $@",
    )

    native.genrule(
        name = name + "_png",
        srcs = [name + ".dot"],
        outs = [name + ".png"],
        cmd = "/usr/bin/dot -Tpng $< -o $@",
        tags = ["manual"], # /usr/bin/dot doesn't exist on buildbots.
    )
