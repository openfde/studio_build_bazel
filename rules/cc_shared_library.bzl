load("@rules_cc//examples:experimental_cc_shared_library.bzl", _cc_shared_library="cc_shared_library")

def cc_shared_library(additional_linker_inputs=[], user_link_flags=[], visibility_file=None, **kwargs):
    linker_inputs = list(additional_linker_inputs)
    link_flags = list(user_link_flags)
    if visibility_file:
        linker_inputs += [visibility_file]
        link_flags += ["-Wl,--version-script=$(location %s)" % visibility_file]
    _cc_shared_library(
        additional_linker_inputs = linker_inputs,
        user_link_flags = link_flags,
        **kwargs)

