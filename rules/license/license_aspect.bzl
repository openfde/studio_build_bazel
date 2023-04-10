load("@rules_license//rules:providers.bzl", "LicenseInfo")
load("//build/bazel/rules:common.bzl", "get_dep_targets")

AndroidLicenseInfo = provider(
    doc = """Provider for license/compliance-related metadata.""",
    fields = dict(
        transitive_meta_lic = "depset of meta_lic files",
        transitive_license_texts = "depset of File objects representing license texts for this transitive closure.",
    ),
)

# TODO: refactor to inmemory, and generate the file at the top level
def create_meta_lics(ctx, rule, label, outputs):
    # Not done: is_container, deps, module_classes
    # Done at APEX level: installed

    # meta_lic = ctx.actions.declare_file(rule.attr.name + ".meta_lic")
    contents = []
    meta_lic_content = []
    meta_lic_content.append("module_name: \"%s\"" % label.name)
    meta_lic_content.append("projects: \"%s\"" % label.package)
    for f in outputs:
        meta_lic_content.append("sources: \"%s\"" % f.path)

    license_texts = []

    # Now, work on this target..
    for l in rule.attr.applicable_licenses:
        per_license = []
        per_license.extend(meta_lic_content)
        info = l[LicenseInfo]
        per_license.append("package_name: \"%s\"" % info.package_name)
        for k in info.license_kinds:
            per_license.append("license_kinds: \"%s\"" % k.name)
            for c in k.conditions:
                per_license.append("license_conditions: \"%s\"" % c)

        per_license.append("license_texts: \"%s\"" % info.license_text.path)
        license_texts.append(info.license_text)
        contents.append("\n".join(per_license))

    # ctx.actions.write(
    #     meta_lic,
    #     "\n".join(meta_lic_content),
    # )
    return contents, license_texts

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

    if not hasattr(ctx.rule.attr, "applicable_licenses") or not ctx.rule.attr.applicable_licenses:
        return [
            AndroidLicenseInfo(
                transitive_meta_lic = depset(transitive = transitive_meta_lic),
                transitive_license_texts = depset(transitive = transitive_license_texts),
            ),
        ]

    meta_lics, license_texts = create_meta_lics(
        ctx,
        ctx.rule,
        target.label,
        target[DefaultInfo].files.to_list(),
    )

    return [
        AndroidLicenseInfo(
            transitive_meta_lic = depset(direct = meta_lics, transitive = transitive_meta_lic),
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
