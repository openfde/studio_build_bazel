"""Providers for license rules."""

LicenseKindInfo = provider(
    doc = """Provides information about a license_kind instance.""",
    fields = {
        "name": "string: Canonical license name",
        "long_name": "string: Human readable license name",
        "label": "Label: The full path to the license kind definition.",
        "conditions": "list(string): List of conditions to be met when using this packages under this license.",
    },
)

LicenseInfo = provider(
    doc = """Provides information about a license instance.""",
    fields = {
        "copyright_notice": "string: Human readable short copyright notice",
        "license_kinds": "list(LicenseKindInfo): License kinds ",
        "license_text": "string: The license file path",
        "package_name": "string: Human readable package name",
        "label": "Label: label of the license rule",
    },
)

LicensedTargetInfo = provider(
    doc = """Lists the licenses directly used by a single target.""",
    fields = {
        "target_under_license": "Label: The target label",
        "licenses": "list(label of a license rule)",
    },
)

def licenses_info():
    return provider(
        doc = """The transitive set of licenses used by a target.""",
        fields = {
            "target_under_license": "Label: The top level target label.",
            "deps": "depset(LicensedTargetInfo): The transitive list of dependencies that have licenses.",
            "licenses": "depset(LicenseInfo)",
            "traces": "list(string) - diagnostic for tracing a dependency relationship to a target.",
        },
    )

# This provider is used by the top-level aspect that is run via Blaze build commands.
ManifestLicensesInfo = licenses_info()

# This provider is used by the aspect that is used by manifest() rules.
TransitiveLicensesInfo = licenses_info()
