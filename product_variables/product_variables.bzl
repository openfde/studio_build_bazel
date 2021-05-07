"""Hard-coded rules for product variables until product config files are
converted and available."""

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

# Corresponds to Product_variables in build/soong/android/variable.go
# Could generate this file as part of bp2build to prevent getting out of sync, but
# changes to variable.go are relatively uncommon
_VARIABLE_PROPERTIES = {
    "Arc": True,
    "Binder32bit": True,
    "Debuggable": True,
    "Enforce_vintf_manifest": True,
    "Eng": True,
    "Flatten_apex": True,
    "Malloc_not_svelte": True,
    "Malloc_pattern_fill_contents": True,
    "Malloc_zero_contents": True,
    "Native_coverage": True,
    "Override_rs_driver": True,
    "Pdk": True,
    "Platform_sdk_version": True,
    "Safestack": True,
    "Treble_linker_namespace": True,
    "Uml": True,
    "Unbundled_build": True,
}

_ARCH_VARIANT_PROPERTIES = {
    "Arc": True,
    "Malloc_not_svelte": True,
    "Malloc_pattern_fill_contents": True,
    "Malloc_zero_contents": True,
    "Native_coverage": True,
    "Pdk": True,
    "Safestack": True,
    "Unbundled_build": True,
}

_ARCHES = [
    "arm",
    "arm64",
    "x86",
    "x86_64",
]

_OSES = [
    "android",
    "darwin",
    "fuchsia",
    "linux",
    "linux_bionic",
    "windows",
]

def product_variable_config(name, product_config_vars):
    for var in _VARIABLE_PROPERTIES:
        # TODO(b/183595873): handle arch-variant -- likely with a config
        # setting specifying a constraint_values with constraint + arch/target
        native.constraint_setting(name = var + "_constraint")
        native.constraint_value(name = var, constraint_setting = var + "_constraint")
        if var not in _ARCH_VARIANT_PROPERTIES:
          continue

        for arch in _ARCHES:
          native.config_setting(
              name = var + "-" + arch,
              constraint_values = [
                  ":" + var,
                  "//build/bazel/arch:" + arch,
                  ],
              )

        for os in _OSES:
          native.config_setting(
              name = var + "-" + os,
              constraint_values = [
                  ":" + var,
                  "//build/bazel/os:" + os,
                  ],
              )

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
        if not _VARIABLE_PROPERTIES.get(var):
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
