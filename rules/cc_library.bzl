def cc_library(**kwargs):
    kwargs.pop("native_bridge_supported")
    native.cc_library(
        **kwargs
    )
