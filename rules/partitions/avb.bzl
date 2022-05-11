
AvbInfo = provider(
    "Android Verified Boot Info. https://source.android.com/security/verifiedboot/avb",
    fields = {
        "key": "A file containing the AVB key",
        "algorithm": "The algorithm to use",
        "rollback_index_location": "The rollback index location",
    },
)


def _avb_impl(ctx):
    return AvbInfo(
        key = ctx.attr.key,
        algorithm = ctx.attr.algorithm,
        rollback_index_location = ctx.attr.rollback_index_location,
    )

avb = rule(
    implementation = _avb_impl,
    attrs = {
        "key": attr.label(allow_single_file = True, mandatory = True),
        "algorithm": attr.string(),
        "rollback_index_location": attr.int(),
    },
)


