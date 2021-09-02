load("@rules_cc//examples:experimental_cc_shared_library.bzl", "CcSharedLibraryInfo", "cc_shared_library")
load(":cc_library_common.bzl", "cc_library_common")

def get_shared_name(name):
    return _get_lib_name(name, "shared")

def get_shared_root_name(name = None, shared_name = get_shared_name(name)):
    return shared_name + "_root"

def get_unstripped_name(name = None, shared_name = get_shared_name(name)):
    return shared_name + "_unstripped"

def get_toc_name(name = None, shared_name = get_shared_name(name)):
    return shared_name + "_toc"

def cc_library_shared(
        name,
        shared_name = get_shared_name(name),
        shared_root_name = get_shared_root_name(shared_name = shared_name),
        unstripped_name = get_unstripped_name(shared_name = shared_name),
        toc_name = get_toc_name(shared_name = shared_name),
        user_link_flags = [],
        dynamic_deps = [],
        version_script = None,
        strip = {},
        features = [],
        **kwargs):
    "Bazel macro to correspond with the cc_library_shared Soong module."

    cc_shared_library(
        name = unstripped_name,
        user_link_flags = user_link_flags,
        # b/184806113: Note this is a pretty a workaround so users don't have to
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
        name = shared_name,
        src = unstripped_name,
        **strip
    )

    shared_library_toc(
        name = toc_name,
        src = shared_name,
    )

    # TODO(alexmarquez): Do we actually need to call this at all?
    #cc_library_common(name, *kwargs)
