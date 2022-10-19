_PRODUCT = "{{PRODUCT}}"
_VARIANT = "{{VARIANT}}"

def _product_transition_impl(settings, attr):
    return {
        "//command_line_option:platforms": "@product_config//products/%s-%s" % (_PRODUCT, _VARIANT),
    }

product_transition = transition(
    implementation = _product_transition_impl,
    inputs = [],
    outputs = [
        "//command_line_option:platforms",
    ],
)
