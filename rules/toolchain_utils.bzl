# Bazel still resolves toolchains even if targets are marked incompatible with
# target_compatible_with, which can cause failures due to the toolchain not being found.
# To work around this issue, some rules make the toolchain optional, but then in their
# impl functions assert that it exists. This helper function can do that assertion.
def verify_toolchain_exists(ctx, toolchain):
    if not ctx.toolchains[toolchain]:
        # Mimic the bazel failure if this toolchain was mandatory
        fail("While resolving toolchains for target %s: No matching toolchains found for types %s.\nTo debug, rerun with --toolchain_resolution_debug='%s'" %
             (str(ctx.label), toolchain, toolchain))
