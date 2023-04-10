load("@rules_license//rules:providers.bzl", "LicenseInfo")
load("//build/bazel/rules:common.bzl", "get_dep_targets")

AndroidLicenseInfo = provider(
    doc = """Provider for license/compliance-related metadata.""",
    fields = dict(
        transitive_meta_lic = "depset of meta_lic files",
        transitive_license_texts = "depset of File objects representing license texts for this transitive closure.",
    ),
)

def _is_container_from_file_extensions(files):
    for f in files:
        if f.extension in ["zip", "tar", "tgz", "tar.gz", "img", "srcszip", "apex", "capex"]:
            return True
    return False

def create_meta_lics(ctx, rule, label, outputs, is_container = False):
    # Not done: is_container, deps (not necessary?), module_classes
    package_names = []
    license_kinds = []
    license_conditions = []
    license_texts = []

    for l in rule.attr.applicable_licenses:
        info = l[LicenseInfo]
        package_names.append(info.package_name)
        for k in info.license_kinds:
            license_kinds.append(k)
            for c in k.conditions:
                license_conditions.append(c)

        license_texts.append(info.license_text)

    meta_lic_struct = struct(
        module_name = label.name,
        projects = label.package,
        sources = [f.path for f in outputs],
        package_name = package_names,
        license_kinds = [k.name for k in license_kinds],
        license_conditions = license_conditions,
        license_texts = [t.path for t in license_texts],
        is_container = is_container or _is_container_from_file_extensions(outputs),
    )
    meta_lic_content = proto.encode_text(meta_lic_struct)
    meta_lic = ctx.actions.declare_file(rule.attr.name + ".meta_lic")

    ctx.actions.write(meta_lic, meta_lic_content)
    return meta_lic, license_texts

def _rule_licenses_aspect_impl(target, ctx):
    if ctx.rule.kind == "_license":
        return AndroidLicenseInfo(
            transitive_meta_lic = depset(),
            transitive_license_texts = depset(),
        )

    transitive_license_texts = []
    transitive_meta_lic = []

    # Collect transitive providers.
    for _, attr_deps in get_dep_targets(ctx.rule.attr, predicate = lambda t: AndroidLicenseInfo in t).items():
        for dep in attr_deps:
            transitive_meta_lic.append(dep[AndroidLicenseInfo].transitive_meta_lic)
            transitive_license_texts.append(dep[AndroidLicenseInfo].transitive_license_texts)

    if not getattr(ctx.rule.attr, "applicable_licenses", []):
        # No applicable licenses, just forward the transitive depsets up the graph.
        return [
            AndroidLicenseInfo(
                transitive_meta_lic = depset(transitive = transitive_meta_lic),
                transitive_license_texts = depset(transitive = transitive_license_texts),
            ),
        ]

    # Create the meta lic text protos for this dependency.
    meta_lic, license_texts = create_meta_lics(
        ctx,
        ctx.rule,
        target.label,
        target[DefaultInfo].files.to_list(),
    )

    return [
        AndroidLicenseInfo(
            transitive_meta_lic = depset(direct = [meta_lic], transitive = transitive_meta_lic),
            transitive_license_texts = depset(direct = license_texts, transitive = transitive_license_texts),
        ),
    ]

license_aspect = aspect(
    doc = """Collect transitive license closure.""",
    implementation = _rule_licenses_aspect_impl,
    attr_aspects = ["*"],
    apply_to_generating_rules = True,
    provides = [AndroidLicenseInfo],
)
