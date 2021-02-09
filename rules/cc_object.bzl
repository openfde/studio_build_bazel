# "cc_object" module copts, taken from build/soong/cc/object.go
_CC_OBJECT_COPTS = ["-fno-addrsig"]

def cc_object(
        name,
        copts = [],
        local_include_dirs = [],
        deps = [],
        native_bridge_supported = False, # TODO: not supported yet.
        **kwargs):
    "Build macro to correspond with the cc_object Soong module."

    # convert local_include_dirs to cc_library header deps
    include_deps = []
    for dir in local_include_dirs:
        dep_name = name + "__" + dir # may contain slashes, but valid label anyway.
        native.cc_library(
            name = dep_name,
            includes = [dir],
            strip_include_prefix = dir,
            hdrs = native.glob([dir + "/**/*.h"]),
        )
        include_deps += [dep_name]

    # combine deps and header deps
    all_deps = deps + include_deps

    native.cc_library(
        name = name,
        copts = _CC_OBJECT_COPTS + copts,
        deps = all_deps,
        **kwargs
    )
