load("@rules_cc//examples:experimental_cc_shared_library.bzl", "cc_shared_library")
load(":cc_library_common.bzl", "cc_library_common", "get_bp2build_lib_name")
load(":stripped_shared_library.bzl", "stripped_shared_library")
load(":generate_toc.bzl", "shared_library_toc")

def get_bp2build_shared_name(name):
    return get_bp2build_lib_name(name, "shared")

def get_shared_root_name(name):
    return name + "_root"

def get_unstripped_name(name):
    return name + "_unstripped"

def get_toc_name(name):
    return name + "_toc"

def cc_library_shared(
        name,
        shared_root_name = None,
        unstripped_name = None,
        toc_name = None,
        user_link_flags = [],
        # TODO(alexmarquez): Should we enable passing in a custom static_deps?
        dynamic_deps = [],
        # TODO(alexmarquez): Should we enable passing in custom roots?
        version_script = None,
        strip = {},
        features = [],
        **kwargs):
    "Bazel macro to correspond with the cc_library_shared Soong module."

    if shared_root_name == None:
        shared_root_name = get_shared_root_name(name)
    if unstripped_name == None:
        unstripped_name = get_unstripped_name(name)
    if toc_name == None:
        toc_name = get_toc_name(name)

    cc_shared_library(
        name = unstripped_name,
        user_link_flags = user_link_flags,
        # b/184806113: Note this is  a workaround so users don't have to
        # declare all transitive static deps used by this target.  It'd be great
        # if a shared library could declare a transitive exported static dep
        # instead of needing to declare each target transitively.
        static_deps = ["//:__subpackages__"] + [shared_root_name],
        dynamic_deps = dynamic_deps,
        version_script = version_script,
        roots = [shared_root_name],
        features = features,
    )

    stripped_shared_library(
        name = name,
        src = unstripped_name,
        **strip
    )

    shared_library_toc(
        name = toc_name,
        src = name,
    )

    # TODO(alexmarquez): Do we actually need to call this at all?
    cc_library_common(
        name,
        False,
        dynamic_deps = dynamic_deps,
        **kwargs
    )
