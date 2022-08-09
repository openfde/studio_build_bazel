"""Rules for declaring the licenses used by a package.

See: go/license-checking-v2
"""

load("//build/bazel/rules/license:providers.bzl", "LicenseInfo", "LicenseKindInfo")

# Debugging verbosity
_VERBOSITY = 0

def _debug(loglevel, msg):
    if _VERBOSITY > loglevel:
        print(msg)  # buildifier: disable=print

#
# license()
#

def _license_impl(ctx):
    provider = LicenseInfo(
        license_kinds = tuple([k[LicenseKindInfo] for k in ctx.attr.license_kinds]),
        copyright_notice = ctx.attr.copyright_notice,
        package_name = ctx.attr.package_name or ctx.build_file_path.rstrip("/BUILD"),
        license_text = ctx.file.license_text,
        label = ctx.label,
    )
    _debug(0, provider)
    return [provider]

_license = rule(
    implementation = _license_impl,
    attrs = {
        "license_kinds": attr.label_list(
            mandatory = False,
            doc = "License kind(s) of this license. If multiple license kinds are" +
                  " listed in the LICENSE file, and they all apply, then all" +
                  " should be listed here. If the user can choose a single one" +
                  " of many, then only list one here.",
            providers = [LicenseKindInfo],
            cfg = "host",
        ),
        "copyright_notice": attr.string(
            doc = "Copyright notice.",
        ),
        "license_text": attr.label(
            allow_single_file = True,
            default = "LICENSE",
            doc = "The license file.",
        ),
        "package_name": attr.string(
            doc = "A human readable name identifying this package." +
                  " This may be used to produce an index of OSS packages used by" +
                  " an applicatation.",
        ),
        "_visibility_lock": attr.label(
            doc = "Target which is only visible to packages allowed to use license." +
                  " This works as a visibility interlock for the rule, even though Starlark" +
                  " does not enforce visibility of the rule itself.",
            allow_single_file = True,
            default = ":license_visibility_lock",
        ),
    },
)

# buildifier: disable=function-docstring-args
def license(
        name,
        license_text = "LICENSE",
        visibility = ["//visibility:public"],
        license_kind = None,
        license_kinds = None,
        copyright_notice = None,
        package_name = None,
        tags = []):
    """Wrapper for license rule.

    Args:
      name: str target name.
      license_text: str Filename of the license file
      visibility: list(label) visibility spec
      license_kind: label a single license_kind. Only one of license_kind or license_kinds may
                    be specified
      license_kinds: list(label) list of license_kind targets.
      copyright_notice: str Copyright notice associated with this package.
      package_name : str A human readable name identifying this package. This
                     may be used to produce an index of OSS packages used by
                     an application.
      tags: list(str) tags applied to the rule
    """
    if license_kind:
        if license_kinds:
            fail("Can not use both license_kind and license_kinds")
        license_kinds = [license_kind]

    # Make sure the file exists as named in the rule. A glob expression that
    # expands to the name of the file is not acceptable.
    #    srcs = native.glob([license_text])
    #    if len(srcs) != 1 or srcs[0] != license_text:
    #        print("Specified license file doesn't exist: %s" % license_text)
    _license(
        name = name,
        #        license_kinds = license_kinds,
        license_text = license_text,
        copyright_notice = copyright_notice,
        package_name = package_name,
        applicable_licenses = [],
        visibility = visibility,
        tags = tags,
        testonly = 0,
    )
