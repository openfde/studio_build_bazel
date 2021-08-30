def generate_progress_graph(name):
    native.genrule(
        name = name +"_graphviz",
        srcs = ["//build/bazel/json_module_graph:%s_deps.json" % name],
        tools = ["//build/bazel/scripts/bp2build-progress"],
        outs = [name + ".gv"],
        cmd = "$(location //build/bazel/scripts/bp2build-progress) graph %s $< > $@" % name,
        tags = ["manual"],
    )

    native.genrule(
        name = name + "_png",
        srcs = [name + ".gv"],
        outs = [name + ".png"],
        cmd = "/usr/bin/dot -Kdot -Tpng $< -o $@",
        tags = ["manual"], # /usr/bin/dot doesn't exist on buildbots.
    )

    native.genrule(
        name = name +"_report",
        srcs = ["//build/bazel/json_module_graph:%s_deps.json" % name],
        tools = ["//build/bazel/scripts/bp2build-progress"],
        outs = [name + ".txt"],
        cmd = "$(location //build/bazel/scripts/bp2build-progress) report %s $< > $@" % name,
        tags = ["manual"],
    )
