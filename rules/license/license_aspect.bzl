load("@rules_license//rules:providers.bzl", "LicenseInfo")
load("//build/bazel/rules:common.bzl", "get_dep_targets")

RuleLicensedDependenciesInfo = provider(
    doc = """Rule's licensed dependencies.""",
    fields = dict(
        transitive_meta_lic = "depset of meta_lic files",
        transitive_license_texts = "depset of File objects representing license texts",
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

    meta_lic_dict = {
        "package_name": "",
        "module_name": "",
        "module_classes": "ETC",  # list?
        "projects": [],
        "license_kinds": [],
        "license_conditions": [],
        "license_texts": [],
        "is_container": False,
        "installed": "",
        "sources": [],
        "deps": [],
    }

    for _, deps in get_dep_targets(ctx.rule.attr, predicate = lambda t: RuleLicensedDependenciesInfo in t).items():
        for dep in deps:
            transitive_meta_lic.append(dep[RuleLicensedDependenciesInfo].transitive_meta_lic)
            transitive_license_texts.append(dep[RuleLicensedDependenciesInfo].transitive_license_texts)

    if "manual" in ctx.rule.attr.tags:
        return [
            RuleLicensedDependenciesInfo(
                transitive_meta_lic = depset(transitive = transitive_meta_lic),
                transitive_license_texts = depset(transitive = transitive_license_texts),
            ),
        ]

    # licenses = []
    if hasattr(ctx.rule.attr, "applicable_licenses"):
        # licenses.extend(ctx.rule.attr.applicable_licenses)
        for l in ctx.rule.attr.applicable_licenses:
            info = l[LicenseInfo]
            meta_lic_dict["package_name"] = info.package_name
            meta_lic_dict["module_name"] = target.label.name
            meta_lic_dict["projects"].append(target.label.package)
            for k in info.license_kinds:
                meta_lic_dict["license_kinds"].append(k.name)
                for c in k.conditions:
                    meta_lic_dict["license_conditions"].append(c)
            meta_lic_dict["license_texts"].append(info.license_text)

            # meta_lic_dict["installed"] = target.label # handled at the apex level
            for f in target[DefaultInfo].files.to_list():
                meta_lic_dict["sources"].append(f)

    meta_lic = ctx.actions.declare_file(ctx.rule.attr.name + ".meta_lic")
    meta_lic_content = []
    meta_lic_content.append("package_name: \"%s\"" % meta_lic_dict["package_name"])
    meta_lic_content.append("module_name: \"%s\"" % meta_lic_dict["module_name"])
    meta_lic_content.append("module_classes: \"%s\"" % meta_lic_dict["module_classes"])
    for p in meta_lic_dict["projects"]:
        meta_lic_content.append("projects: \"%s\"" % p)
    for l in meta_lic_dict["license_kinds"]:
        meta_lic_content.append("license_kinds: \"%s\"" % l)
    for l in meta_lic_dict["license_conditions"]:
        meta_lic_content.append("license_conditions: \"%s\"" % l)
    for l in meta_lic_dict["license_texts"]:
        meta_lic_content.append("license_texts: \"%s\"" % l.path)
    meta_lic_content.append("is_container: " + str(meta_lic_dict["is_container"]).lower())

    # meta_lic_content.append("installed: \"%s\"" % meta_lic_dict["installed"]) # handled at the apex level
    for s in meta_lic_dict["sources"]:
        meta_lic_content.append("sources: \"%s\"" % s.path)
    for d in meta_lic_dict["deps"]:
        meta_lic_content.append("deps: \"%s\"" % d)

    content = "\n".join(meta_lic_content)

    # print(content)
    ctx.actions.write(
        meta_lic,
        content,
    )

    return [
        RuleLicensedDependenciesInfo(
            transitive_meta_lic = depset(direct = [meta_lic], transitive = transitive_meta_lic),
            transitive_license_texts = depset(direct = meta_lic_dict["license_texts"], transitive = transitive_license_texts),
        ),
    ]

license_aspect = aspect(
    doc = """Collect transitive license closure.""",
    implementation = _rule_licenses_aspect_impl,
    attr_aspects = ["*"],
    apply_to_generating_rules = True,
    provides = [RuleLicensedDependenciesInfo],
)
