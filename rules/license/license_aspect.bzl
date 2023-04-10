load("@rules_license//rules:providers.bzl", "LicenseInfo")
load("//build/bazel/rules:common.bzl", "get_dep_targets")

RuleLicensedDependenciesInfo = provider(
    doc = """Rule's licensed dependencies.""",
    fields = dict(
        # license_closure = "depset(license) for the rule and its licensed dependencies",
        transitive_meta_lic = "depset of meta_lic files",
        transitive_license_texts = "depset of File objects representing license texts",
    ),
)

def _maybe_expand(rule, transitive_licenses):
    if not RuleLicensedDependenciesInfo in rule:
        return
    dep_info = rule[RuleLicensedDependenciesInfo]
    if hasattr(dep_info, "license_closure"):
        transitive_licenses.append(dep_info.license_closure)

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
            # license_closure = depset(licenses, transitive = transitive_licenses),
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

_license_kind_template = """
      {{
        "target": "{kind_path}",
        "name": "{kind_name}",
        "conditions": {kind_conditions}
      }}"""

def _license_kind_to_json(kind):
    return _license_kind_template.format(kind_name = kind.name, kind_path = kind.label, kind_conditions = kind.conditions)

def _quotes_or_null(s):
    if not s:
        return "null"
    return s

def _license_file(license_rule):
    file = license_rule[LicenseInfo].license_text
    return file if file and file.basename != "__NO_LICENSE__" else struct(path = "")

def _divine_package_name(license):
    if license.package_name:
        return license.package_name.removeprefix("external").removesuffix("BUILD.bazel").replace("/", " ").strip()
    return license.rule.name.removeprefix("external_").removesuffix("_license").replace("_", " ")

def license_map(deps):
    """Collects license to licensees map for the given set of rule targets.

    TODO(asmundak): at the moment licensees lists are all empty because collecting
    the licensees turned out to be too slow. Restore this later.
    Args:
        deps: list of rule targets
    Returns:
        dictionary mapping a license to its licensees
    """
    transitive_licenses = []
    for d in deps:
        _maybe_expand(d, transitive_licenses)

    # Each rule provides the closure of its licenses, let us build the
    # reverse map. A minor quirk is that for some reason there may be
    # multiple license instances with with the same label. Use the
    # intermediary dict to map rule's label to its first instance
    license_by_label = dict()
    licensees = dict()
    for lic in depset(transitive = transitive_licenses).to_list():
        label = lic[LicenseInfo].label.name
        if not label in license_by_label:
            license_by_label[label] = lic
            licensees[lic] = []
    return licensees

_license_template = """  {{
    "rule": "{rule}",
    "license_kinds": [{kinds}
    ],
    "copyright_notice": "{copyright_notice}",
    "package_name": "{package_name}",
    "package_url": {package_url},
    "package_version": {package_version},
    "license_text": "{license_text}",
    "licensees": [
        "{licensees}"
    ]
    \n  }}"""

def _used_license_to_json(license_rule, licensed_rules):
    license = license_rule[LicenseInfo]
    return _license_template.format(
        rule = license.label.name,
        copyright_notice = license.copyright_notice,
        package_name = _divine_package_name(license),
        package_url = _quotes_or_null(license.package_url),
        package_version = _quotes_or_null(license.package_version),
        license_text = _license_file(license_rule).path,
        kinds = ",\n".join([_license_kind_to_json(kind) for kind in license.license_kinds]),
        licensees = "\",\n        \"".join([r for r in licensed_rules]),
    )

def license_map_to_json(licensees):
    """Returns an array of JSON representations of a license and its licensees. """
    return [_used_license_to_json(lic, rules) for lic, rules in licensees.items()]

def license_map_notice_files(licensees):
    """Returns an array of license text files for the given licensee map.

    Args:
        licensees: dict returned by license_map() call
    Returns:
        the list of notice files this licensees map depends on.
    """
    notice_files = []
    for lic in licensees.keys():
        file = _license_file(lic)
        if file.path:
            notice_files.append(file)
    return notice_files
