load("@rules_license//rules:providers.bzl", "LicenseInfo")
load("//build/bazel/rules:common.bzl", "get_dep_targets")

RuleLicensedDependenciesInfo = provider(
    doc = """Provider for license/compliance-related metadata.""",
    fields = dict(
        transitive_meta_lic = "depset of meta_lic files",
        transitive_license_texts = "depset of File objects representing license texts for this transitive closure.",
    ),
)

def _rule_licenses_aspect_impl(target, ctx):
    if ctx.rule.kind == "_license":
        return RuleLicensedDependenciesInfo(
            transitive_meta_lic = depset(),
            transitive_license_texts = depset(),
        )

    transitive_license_texts = []
    transitive_meta_lic = []

    # Collect transitive providers.
    for _, attr_deps in get_dep_targets(ctx.rule.attr, predicate = lambda t: RuleLicensedDependenciesInfo in t).items():
        for dep in attr_deps:
            transitive_meta_lic.append(dep[RuleLicensedDependenciesInfo].transitive_meta_lic)
            transitive_license_texts.append(dep[RuleLicensedDependenciesInfo].transitive_license_texts)

    if "manual" in ctx.rule.attr.tags or not hasattr(ctx.rule.attr, "applicable_licenses") or not ctx.rule.attr.applicable_licenses:
        # Don't generate licenses for manual/internal targets.
        return [
            RuleLicensedDependenciesInfo(
                transitive_meta_lic = depset(transitive = transitive_meta_lic),
                transitive_license_texts = depset(transitive = transitive_license_texts),
            ),
        ]

    meta_lic = ctx.actions.declare_file(ctx.rule.attr.name + ".meta_lic")
    meta_lic_content = []
    meta_lic_content.append("module_name: \"%s\"" % target.label.name)
    meta_lic_content.append("projects: \"%s\"" % target.label.package)

    license_texts = []

    # Now, work on this target..
    for l in ctx.rule.attr.applicable_licenses:
        info = l[LicenseInfo]
        meta_lic_content.append("package_name: \"%s\"" % info.package_name)
        for k in info.license_kinds:
            meta_lic_content.append("license_kinds: \"%s\"" % k.name)
            for c in k.conditions:
                meta_lic_content.append("license_conditions: \"%s\"" % c)

        meta_lic_content.append("license_texts: \"%s\"" % info.license_text.path)
        license_texts.append(info.license_text)

        for f in target[DefaultInfo].files.to_list():
            meta_lic_content.append("sources: \"%s\"" % f.path)

    # Not done: is_container, deps, module_classes
    # Done at APEX level: installed
    content = "\n".join(meta_lic_content)
    ctx.actions.write(
        meta_lic,
        content,
    )

    return [
        RuleLicensedDependenciesInfo(
            transitive_meta_lic = depset(direct = [meta_lic], transitive = transitive_meta_lic),
            transitive_license_texts = depset(direct = license_texts, transitive = transitive_license_texts),
        ),
    ]

license_aspect = aspect(
    doc = """Collect transitive license closure.""",
    implementation = _rule_licenses_aspect_impl,
    attr_aspects = ["*"],
    apply_to_generating_rules = True,
    provides = [RuleLicensedDependenciesInfo],
)
