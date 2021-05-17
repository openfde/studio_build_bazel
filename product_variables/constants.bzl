"""Constants for product variables based on information in variable.go"""

# Stored as a map to provide easy checks for existence
_variable_properties = {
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

_arch_variant_product_variables = [
    "Arc",
    "Malloc_not_svelte",
    "Malloc_pattern_fill_contents",
    "Malloc_zero_contents",
    "Native_coverage",
    "Pdk",
    "Safestack",
    "Unbundled_build",
]

_arch_variant_to_constraints = {
    "arm": "//build/bazel/platforms/arch:arm",
    "arm64": "//build/bazel/platforms/arch:arm64",
    "x86": "//build/bazel/platforms/arch:x86",
    "x86_64": "//build/bazel/platforms/arch:x86_64",
    "android": "//build/bazel/platforms/os:android",
    "darwin": "//build/bazel/platforms/os:darwin",
    "fuchsia": "//build/bazel/platforms/os:fuchsia",
    "linux": "//build/bazel/platforms/os:linux",
    "linux_bionic": "//build/bazel/platforms/os:linux_bionic",
    "windows": "//build/bazel/platforms/os:windows",
}

constants = struct(
    ProductVariables = _variable_properties,
    ArchVariantProductVariables = _arch_variant_product_variables,
    ArchVariantToConstraints = _arch_variant_to_constraints,
)
