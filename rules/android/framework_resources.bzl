load("@bazel_skylib//lib:paths.bzl", "paths")
load("@rules_android//rules/android_binary_internal:rule.bzl", "sanitize_attrs")
load("@rules_android//rules/android_binary_internal:attrs.bzl", _BASE_ATTRS = "ATTRS")
load(
    "@rules_android//rules:processing_pipeline.bzl",
    "ProviderInfo",
    "processing_pipeline",
)
load("@rules_android//rules:java.bzl", "java")
load("@rules_android//rules:common.bzl", "common")
load("@rules_android//rules:busybox.bzl", _busybox = "busybox")
load(
    "@rules_android//rules:utils.bzl",
    "get_android_sdk",
    "get_android_toolchain",
)
load("android_app_certificate.bzl", "android_app_certificate_with_default_cert")
load("android_app_keystore.bzl", "android_app_keystore")

def impl(ctx):
    """The rule implementation.

    Args:
      ctx: The context.

    Returns:
      A list of providers.
    """
    java_package = java.resolve_package_from_label(ctx.label, ctx.attr.custom_package)

    host_javabase = common.get_host_javabase(ctx)
    aapt = get_android_toolchain(ctx).aapt2.files_to_run
    busybox = get_android_toolchain(ctx).android_resources_busybox.files_to_run
    assets_dir = ctx.attr.assets_dir
    compiled_resources = ctx.actions.declare_file(
        "_migrated/" + ctx.label.name + "_symbols/symbols.zip",
    )
    _busybox.compile(
        ctx,
        out_file = compiled_resources,
        resource_files = ctx.files.resource_files,
        aapt = aapt,
        busybox = busybox,
        host_javabase = host_javabase,
    )

    # The resource processor busybox runs the same aapt2 compile command with
    # and without --pseudo-localize, and places the output in the "default" and
    # "generated" top-level folders of symbol.zip, respectively. This results in
    # duplicated resources under "default" and "generated", which would normally
    # be resolved by resource merging (when using the android rules). Resource
    # merging, however, does not properly handle product tags, and should not be
    # needed to build framework resources as they have no dependencies. As Soong
    # always calls aapt2 with --pseudo-localize, this is resolved by deleting
    # the "default" top-level directory from the symbols.zip output of the
    # compile step.
    merged_resources = ctx.actions.declare_file(
        "_migrated/" + ctx.label.name + "_symbols/symbols_merged.zip",
    )
    merge_args = ctx.actions.args()
    merge_args.add("-i", compiled_resources)
    merge_args.add("-o", merged_resources)
    merge_args.add("-x", "default/**/*")
    ctx.actions.run(
        inputs = [compiled_resources],
        outputs = [merged_resources],
        executable = ctx.executable._zip2zip,
        arguments = [merge_args],
        mnemonic = "ExcludeDefaultResources",
    )

    apk = ctx.actions.declare_file(
        "_migrated/" + ctx.label.name + "_files/library.ap_",
    )
    r_java = ctx.actions.declare_file(
        "_migrated/" + ctx.label.name + ".srcjar",
    )
    r_txt = ctx.actions.declare_file(
        "_migrated/" + ctx.label.name + "_symbols/R.txt",
    )
    proguard_cfg = ctx.actions.declare_file(
        "_migrated/proguard/%s/_%s_proguard.cfg" % (ctx.label.name, ctx.label.name),
    )
    java_srcs_dir = ctx.actions.declare_directory("_migrated/resource_jar_sources")
    link_args = ctx.actions.args()
    link_args.add("link")
    link_args.add("-o", apk)
    link_args.add("--private-symbols", "com.android.internal")
    link_args.add("--no-auto-version")
    link_args.add("--auto-add-overlay")
    link_args.add("--enable-sparse-encoding")
    link_args.add("--no-static-lib-packages")
    link_args.add("--manifest", ctx.file.manifest)
    link_args.add("-A", paths.join(paths.dirname(ctx.build_file_path), assets_dir))

    # TODO: read all below args from attributes and/or product variables as needed.
    link_args.add("--min-sdk-version", "VanillaIceCream")
    link_args.add("--target-sdk-version", "VanillaIceCream")
    link_args.add("--version-code", "33")
    link_args.add("--version-name", "VanillaIceCream")
    link_args.add("--product", "default")
    link_args.add("-c", "en_US,af_ZA,am_ET,ar_EG,ar_XB,as_IN,az_AZ,be_BY,bg_BG,bn_BD,bs_BA,ca_ES,cs_CZ,da_DK,de_DE,el_GR,en_AU,en_CA,en_GB,en_IN,en_XA,es_ES,es_US,et_EE,eu_ES,fa_IR,fi_FI,fr_CA,fr_FR,gl_ES,gu_IN,hi_IN,hr_HR,hu_HU,hy_AM,in_ID,is_IS,it_IT,iw_IL,ja_JP,ka_GE,kk_KZ,km_KH,kn_IN,ko_KR,ky_KG,lo_LA,lt_LT,lv_LV,mk_MK,ml_IN,mn_MN,mr_IN,ms_MY,my_MM,nb_NO,ne_NP,nl_NL,or_IN,pa_IN,pl_PL,pt_BR,pt_PT,ro_RO,ru_RU,si_LK,sk_SK,sl_SI,sq_AL,sr_Latn_RS,sr_RS,sv_SE,sw_TZ,ta_IN,te_IN,th_TH,tl_PH,tr_TR,uk_UA,ur_PK,uz_UZ,vi_VN,zh_CN,zh_HK,zh_TW,zu_ZA")
    link_args.add("--java", java_srcs_dir.path)
    link_args.add("--proguard", proguard_cfg)
    link_args.add("--output-text-symbols", r_txt)
    link_args.add(merged_resources)
    ctx.actions.run(
        inputs = [merged_resources, ctx.file.manifest] + ctx.files.assets,
        outputs = [apk, java_srcs_dir, proguard_cfg, r_txt],
        executable = aapt,
        arguments = [link_args],
        mnemonic = "AaptLinkFrameworkRes",
        progress_message = "Linking Framework Resources with Aapt...",
    )
    srcjar_args = ctx.actions.args()
    srcjar_args.add("-write_if_changed")
    srcjar_args.add("-jar")
    srcjar_args.add("-o", r_java)
    srcjar_args.add("-C", java_srcs_dir.path)
    srcjar_args.add("-D", java_srcs_dir.path)
    ctx.actions.run(
        inputs = [java_srcs_dir],
        outputs = [r_java],
        executable = ctx.executable._soong_zip,
        arguments = [srcjar_args],
        mnemonic = "FrameworkResSrcJar",
    )

    out_class_jar = ctx.actions.declare_file(
        "_migrated/" + ctx.label.name + "_resources.jar",
    )

    _busybox.generate_binary_r(
        ctx,
        out_class_jar = out_class_jar,
        r_txt = r_txt,
        manifest = ctx.file.manifest,
        package_for_r = java_package,
        busybox = busybox,
        host_javabase = host_javabase,
    )

    fake_proto_manifest = ctx.actions.declare_file("fake/manifest.pb")
    ctx.actions.run_shell(
        inputs = [],
        outputs = [fake_proto_manifest],
        command = "touch {}".format(fake_proto_manifest.path),
        tools = [],
    )
    return [
        AndroidApplicationResourceInfo(
            resource_apk = apk,
            resource_java_src_jar = r_java,
            resource_java_class_jar = out_class_jar,
            manifest = ctx.file.manifest,
            resource_proguard_config = proguard_cfg,
            main_dex_proguard_config = None,
            r_txt = r_txt,
            resources_zip = None,
            databinding_info = None,
            should_compile_java_srcs = False,
        ),
        JavaInfo(output_jar = out_class_jar, compile_jar = out_class_jar, source_jar = r_java, manifest_proto = fake_proto_manifest),
        DataBindingV2Info(
            databinding_v2_providers_in_deps = [],
            databinding_v2_providers_in_exports = [],
        ),
        DefaultInfo(files = depset([apk])),
        OutputGroupInfo(
            srcjar = depset([r_java]),
            classjar = depset([out_class_jar]),
        ),
    ]

ATTRS = {key: _BASE_ATTRS[key] for key in _BASE_ATTRS.keys() if key in [
    "assets",
    "assets_dir",
    "custom_package",
    "manifest",
    "resource_files",
    "deps",
] or key.startswith("_")} | dict(
    resource_zips = attr.label_list(
        allow_files = True,
    ),
    _soong_zip = attr.label(allow_single_file = True, cfg = "exec", executable = True, default = "//build/soong/zip/cmd:soong_zip"),
    _zip2zip = attr.label(allow_single_file = True, cfg = "exec", executable = True, default = "//build/soong/cmd/zip2zip:zip2zip"),
)

framework_resources_internal = rule(
    attrs = ATTRS,
    implementation = impl,
    provides = [AndroidApplicationResourceInfo, OutputGroupInfo],
    toolchains = ["@rules_android//toolchains/android:toolchain_type"],
    fragments = ["android"],
)

def _framework_resources_helper(**attrs):
    framework_resources_internal_name = ":" + attrs["name"] + common.PACKAGED_RESOURCES_SUFFIX
    framework_resources_internal(
        **sanitize_attrs(dict(
            attrs,
            name = framework_resources_internal_name[1:],
            visibility = ["//visibility:private"],
        ), ATTRS.keys())
    )

    native.android_binary(
        application_resources = framework_resources_internal_name,
        **attrs
    )

def framework_resources(
        name,
        certificate = None,
        certificate_name = None,
        tags = [],
        target_compatible_with = [],
        visibility = None,
        **kwargs):
    if certificate and certificate_name:
        fail("Cannot use both certificate_name and certificate attributes together. Use only one of them.")

    debug_signing_keys = kwargs.pop("debug_signing_keys", [])

    if certificate or certificate_name:
        if certificate_name:
            app_cert_name = name + "_app_certificate"
            android_app_certificate_with_default_cert(
                name = app_cert_name,
                cert_name = certificate_name,
            )
            certificate = ":" + app_cert_name

        app_keystore_name = name + "_keystore"
        android_app_keystore(
            name = app_keystore_name,
            certificate = certificate,
        )

        debug_signing_keys.append(app_keystore_name)

    _framework_resources_helper(
        name = name,
        debug_signing_keys = debug_signing_keys,
        target_compatible_with = target_compatible_with,
        tags = tags + ["manual"],
        visibility = ["//visibility:private"],
        **kwargs
    )
