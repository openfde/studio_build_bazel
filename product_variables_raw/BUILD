
load("@product_variables//:product_variables.bzl", "product_variables")


genrule(
    name = "product_variables_raw",
    outs = ["output"],
    cmd = "echo "+product_variables["PRODUCT_PACKAGES"]+" > $@"
)
