def cc_library(
        name = name,
        native_bridge_supported = False, # TODO: not supported yet
        **kwargs):

    native.cc_library(
        name = name,
        **kwargs
    )
