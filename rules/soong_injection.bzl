def _var_or_none(rctx, var):
    if var in rctx.os.environ:
        print(var + " IS " + rctx.os.environ[var])
        return rctx.os.environ[var]
    else:
        return None

def _impl(rctx):
    rctx.file("WORKSPACE", "")
    build_dir_var = _var_or_none(rctx, "BUILD_DIR")
    out_dir_var = _var_or_none(rctx, "OUT_DIR")
    top_var = _var_or_none(rctx, "TOP")

    # Since the set of variables changes between standalone and mixed mode
    # builds, this probably results in the unnecessary regeneration of the
    # @soong_injection repository when switching back and forth between
    # the two.
    #
    # This is good enough for now, but it would be nice to fix this
    # eventually, probably by relying on a single environment variable that
    # is consistent between the two ways to invoke Bazel.
    if build_dir_var != None:
        print("BUILD_DIR")
        build_dir = build_dir_var
    elif out_dir_var != None:
        print("OUTDIR")
        build_dir = out_dir_var + "/soong"
    elif top_var != None:
        print("TOPDIR")
        build_dir = top_var + "/out/soong"
    else:
        print("WORKSPACE")
        build_dir = str(rctx.path(Label("//:BUILD")).dirname.dirname)

    print("BUILDDIR: " + build_dir)
    soong_injection_dir = build_dir + "/soong_injection"
    rctx.symlink(soong_injection_dir + "/mixed_builds", "mixed_builds")
    rctx.symlink(soong_injection_dir + "/cc_toolchain", "cc_toolchain")

soong_injection_repository = repository_rule(
    implementation = _impl,
    environ = ["BUILD_DIR", "OUT_DIR", "TOP"],
)
