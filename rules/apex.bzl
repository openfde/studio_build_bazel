# $ m aapt2 apexer apex_compression_tool aprotoc avbtool conv_apex_manifest
# deapexer dep_fixer e2fsdroid extract_apks jsonmodify make_f2fs merge_zips
# mke2fs resize2fs sbox sefcontext_compile sload_f2fs soong_javac_wrapper
# soong_zip symbol_inject zipalign zipsync

def _apex_rule_impl(ctx):
    # conv_apex_manifest
    apex_manifest_json = ctx.file.manifest
    apex_manifest_pb = ctx.actions.declare_file("apex_manifest.pb")

    ctx.actions.run(
        outputs = [apex_manifest_pb],
        inputs = [ctx.file.manifest],
        executable = ctx.executable._conv_apex_manifest,
        arguments = ["proto", apex_manifest_json.path, "-o", apex_manifest_pb.path],
        mnemonic = "ConvApexManifest"
    )

    # apexer
    file_contexts = ctx.file.file_contexts
    canned_fs_config = ctx.file.canned_fs_config
    privkey = ctx.file.key
    pubkey = ctx.file.pubkey

    apex_output = ctx.actions.declare_file(ctx.attr.name + ".apex")

    args = ctx.actions.args()
    args.add("--verbose")
    args.add("--force")
    args.add("--include_build_info")
    args.add("--apexer_tool_path")
    # args.add("/usr/local/google/home/jingwen/aosp/master/prebuilts/sdk/tools/linux/bin")
    # TODO - these are host deps
    args.add("/usr/local/google/home/jingwen/aosp/master/out/soong/host/linux-x86/bin:/usr/local/google/home/jingwen/aosp/master/prebuilts/sdk/tools/linux/bin")
    args.add_all(["--manifest", apex_manifest_pb.path])
    args.add_all(["--manifest_json", apex_manifest_json.path])
    args.add_all(["--file_contexts", file_contexts.path])
    args.add_all(["--canned_fs_config", canned_fs_config.path])
    args.add_all(["--key", privkey.path])
    args.add_all(["--pubkey", pubkey.path])
    args.add_all(["--payload_type", "image"])
    args.add_all(["--target_sdk_version", "10000"])
    args.add_all(["--min_sdk_version", ctx.attr.min_sdk_version])
    args.add_all(["--payload_fs_type", "ext4"])
    args.add("/tmp/testapex")
    args.add(apex_output.path)

    ctx.actions.run(
        inputs = [apex_manifest_json, apex_manifest_pb, file_contexts, canned_fs_config, privkey, pubkey, ctx.file._android_jar],
        outputs = [apex_output],
        executable = ctx.executable._apexer,
        arguments = [args],
        mnemonic = "Apexer",
    )

    files_to_build = depset([apex_output])

    return [
        DefaultInfo(files = files_to_build)
    ]

_apex = rule(
    implementation = _apex_rule_impl,
    attrs = {
        "manifest": attr.label(allow_single_file = [".json"]),
        "android_manifest": attr.label(allow_single_file = [".xml"]),
        "file_contexts": attr.label(allow_single_file = True),
        "key": attr.label(allow_single_file = True),
        # "key": attr.label(allow_single_file = True, default = "//build/bazel/examples/apex/minimal:build.bazel.examples.apex.minimal.pem"),
        "certificate": attr.label(allow_single_file = True),
        "min_sdk_version": attr.string(),
        "updatable": attr.bool(default = True),
        "installable": attr.bool(default = True),
        "native_shared_libs": attr.label_list(),
        "binaries": attr.label_list(),
        "pubkey": attr.label(allow_single_file = True, default = "//build/bazel/examples/apex/minimal:build.bazel.examples.apex.minimal.avbpubkey"),
        "canned_fs_config": attr.label(allow_single_file = True, default = "//build/bazel/examples/apex/minimal:canned_fs_config"),
        # "file_contexts": attr.label(allow_single_file = True, default = "//build/bazel/examples/apex/minimal:file_contexts"),
        "_apexer": attr.label(
            allow_single_file = True,
            cfg = "host",
            executable = True,
            default = "//build/bazel/rules/prebuilts:apexer"
        ),
        "_conv_apex_manifest": attr.label(
            allow_single_file = True,
            cfg = "host",
            executable = True,
            default = "//build/bazel/rules/prebuilts:conv_apex_manifest"
        ),
        "_android_jar": attr.label(
            allow_single_file = True,
            cfg = "host",
            default = "//prebuilts/sdk/current:public/android.jar",
        ),
    },
)

def apex(
    name,
    manifest = "apex_manifest.json",
    android_manifest = None,
    file_contexts = None,
    key = None,
    certificate = None,
    min_sdk_version = None,
    updatable = True,
    installable = True,
    native_shared_libs = [],
    binaries = [],
    **kwargs):
    "Bazel macro to correspond with the APEX bundle Soong module."

    _apex(
        name = name,
        manifest = manifest,
        android_manifest = android_manifest,
        file_contexts = file_contexts,
        key = key,
        certificate = certificate,
        min_sdk_version = min_sdk_version,
        updatable = updatable,
        installable = installable,
        native_shared_libs = native_shared_libs,
        binaries = binaries,
        **kwargs,
    )
