"""Hard-coded rules for product variables until product config files are
converted and available."""
load(":soong_vars.bzl", "variable_properties")

def _product_variables_providing_rule_impl(ctx):
    return [
        platform_common.TemplateVariableInfo(ctx.attr.variables),
    ]

# Values taken from https://cs.android.com/android/platform/superproject/+/master:build/soong/android/variable.go;l=412;drc=7b85eeb41ef3e6d2cf44558d3f54f9ed1b247036
product_variables_providing_rule = rule(
    implementation = _product_variables_providing_rule_impl,
    attrs = {
        "variables": attr.string_dict(),
    },
)


def product_variable_config(name, product_config_vars):
    # Native_coverage is not set within soong.variables, but is hardcoded
    # within config.go NewConfig
    product_config_vars["Native_coverage"] = (
        product_config_vars.get("ClangCoverage", False) or
        product_config_vars.get("GcovCoverage", False)
    )

    providing_vars = {}
    constraints = []
    for (var, value) in product_config_vars.items():
        # TODO(b/187323817): determine how to handle remaining product
        # variables not used in product_variables
        if not variable_properties.get(var):
            continue

        # variable.go excludes nil values
        add_constraint = (value != None)
        if type(value) == "bool":
            providing_vars[var] = str(1 if value else 0)

            # and special cases bools
            add_constraint = value
        elif type(value) == "list":
            providing_vars[var] = ",".join(value)
        elif type(value) == "int":
            providing_vars[var] = str(value)
        elif type(value) == "string":
            providing_vars[var] = value

        if add_constraint:
            constraints.append(":" + var)

    native.platform(
        name = "android_product",
        constraint_values = constraints,
    )

    arch = product_config_vars.get("DeviceArch")
    fuchsia = product_config_vars.get("Fuchisa", False)
    os = "fuchsia" if fuchsia else "android"

    native.alias(
        name = "product_config",
        actual = "//build/bazel/platforms:" + os + "_" + arch,
    )

    product_variables_providing_rule(
        name = name,
        variables = providing_vars,
    )
