load("@soong_injection//product_config:product_variables.bzl", "product_vars")

FEATURES_ATTR_KEY = "features"
LINKOPTS_ATTR_KEY = "linkopts"
CLI_FEATURES_KEY = "//command_line_options:features"
CFI_FEATURE = "android_cfi"
ANTI_CFI_FEATURE = "-" + CFI_FEATURE
EXPORTS_MAP_FEATURE = "android_cfi_exports_map"
VERSION_SCRIPT_PREFIX = "-Wl,--version-script"

# This handles local enablement and disablement of CFI via product variable, as
# well as propagation down the dependency graph.
def apply_cfi_transition(settings, attr):
    features = getattr(attr, FEATURES_ATTR_KEY)
    linkopts = getattr(attr, LINKOPTS_ATTR_KEY)

    new_cli_features = list(settings[CLI_FEATURES_KEY])
    path = native.package_name()

    if (
        not product_vars.get("EnableCFI", False) or
        path_in_list(path, product_vars.get("CFIExcludePaths", []))
    ):
        new_cli_features.append(ANTI_CFI_FEATURE)
    elif (
        path_in_list(path, product_vars.get("CFIIncludePaths", [])) and
        CFI_FEATURE not in settings[CLI_FEATURES_KEY]
    ):
        new_cli_features.append(CFI_FEATURE)

    # Counterintuitive though it may be, we propagate not only the enablement
    # of CFI down the dependency graph, but also its disablement
    if CFI_FEATURE in features and CFI_FEATURE not in new_cli_features:
        new_cli_features.append(CFI_FEATURE)
    elif CFI_FEATURE not in settings[CLI_FEATURES_KEY]:
        new_cli_features.append(ANTI_CFI_FEATURE)

    for opt in linkopts:
        if VERSION_SCRIPT_PREFIX in opt:
            new_cli_features.append(EXPORTS_MAP_FEATURE)

    return {
        CLI_FEATURES_KEY: new_cli_features,
    }

def path_in_list(path, list):
    for value in list:
        if path.startswith(value):
            return True
    return False
