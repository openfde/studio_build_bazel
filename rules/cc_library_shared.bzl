load("@rules_cc//examples:experimental_cc_shared_library.bzl", "cc_shared_library")
load(":cc_library_static.bzl", "cc_library_static")
load(":stripped_shared_library.bzl", "stripped_shared_library")
load(":generate_toc.bzl", "shared_library_toc")

def cc_library_shared(
        name,
        # Common arguments between shared_root and the shared library
        features = [],
        dynamic_deps = [],

        # Ultimately _static arguments for shared_root production
        srcs = [],
        srcs_c = [],
        srcs_as = [],
        copts = [],
        cppflags = [],
        conlyflags = [],
        asflags = [],
        hdrs = [],
        implementation_deps = [],
        deps = [],
        whole_archive_deps = [],
        root_dynamic_deps = [],
        system_dynamic_deps = None,
        includes = [],
        linkopts = [],
        rtti = False,
        use_libcrt = True,

        # Purely _shared arguments
        user_link_flags = [],
        version_script = None,
        strip = {},

        # Arguments/features expected from existing code but which are irrelevant
        # FIXME(alexmarquez): To remove once offender is fixed
        #linkstatic = False,
        **kwargs):
    "Bazel macro to correspond with the cc_library_shared Soong module."

    shared_root_name = name + "_root"
    unstripped_name = name + "_unstripped"
    toc_name = name + "_toc"

    # The static library at the root of the shared library.
    # This may be distinct from the static version of the library if e.g.
    # the static-variant srcs are different than the shared-variant srcs.
    cc_library_static(
        name = shared_root_name,
        hdrs = hdrs,
        srcs = srcs,
        srcs_c = srcs_c,
        srcs_as = srcs_as,
        copts = copts,
        cppflags = cppflags,
        conlyflags = conlyflags,
        asflags = asflags,
        includes = includes,
        linkopts = linkopts,
        rtti = rtti,
        whole_archive_deps = whole_archive_deps,
        implementation_deps = implementation_deps,
        dynamic_deps = dynamic_deps,
        system_dynamic_deps = system_dynamic_deps,
        deps = deps,
        features = features,
    )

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
        **kwargs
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

    # FIXME(alexmarquez): Create new Starlark rule and infra to integrate toc et al
