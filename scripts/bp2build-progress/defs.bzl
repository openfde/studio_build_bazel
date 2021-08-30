def generate_progress_graph(name):
    native.genrule(
        name = name +"_graphviz",
        srcs = ["modules/%s.in" % name],
        tools = ["//build/bazel/scripts/bp2build-progress:process-dot"],
        outs = [name + ".gv"],
        cmd = "$(location //build/bazel/scripts/bp2build-progress:process-dot) $< > $@",
    )

    native.genrule(
        name = name + "_png",
        srcs = [name + ".gv"],
        outs = [name + ".png"],
        cmd = "/usr/bin/dot -Tpng $< -o $@",
        tags = ["manual"], # /usr/bin/dot doesn't exist on buildbots.
    )
