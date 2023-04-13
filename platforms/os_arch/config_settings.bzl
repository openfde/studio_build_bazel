load("//build/bazel/product_config:android_product.bzl", "host_platforms")

def host_platform_config_settings():
    for name, constraints in host_platforms.items():
        native.config_setting(
            name = name,
            constraint_values = constraints,
        )
