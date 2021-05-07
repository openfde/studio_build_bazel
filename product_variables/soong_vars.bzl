# Corresponds to Product_variables in build/soong/android/variable.go
# Could generate this file as part of bp2build to prevent getting out of sync, but
# changes to variable.go are relatively uncommon
variable_properties = {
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

arch_variant_properties = {
    "Arc": True,
    "Malloc_not_svelte": True,
    "Malloc_pattern_fill_contents": True,
    "Malloc_zero_contents": True,
    "Native_coverage": True,
    "Pdk": True,
    "Safestack": True,
    "Unbundled_build": True,
}

arches = [
    "arm",
    "arm64",
    "x86",
    "x86_64",
]

oses = [
    "android",
    "darwin",
    "fuchsia",
    "linux",
    "linux_bionic",
    "windows",
]
