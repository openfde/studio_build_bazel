"""TODO(eakammer): Write module docstring."""

def android_platform(name, constraint_values):
    native.platform(
        name = name,
        constraint_values = constraint_values,
        parents = [
            "//build/bazel/product_variables:android_product_config",
        ],
    )
