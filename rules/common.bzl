def get_dep_targets(ctx, predicate, skipped_attributes = []):
    """get_dep_targets returns all targets listed in the current rule's attributes

    Args:
        predicate (function(Target) -> bool): a function used to filter out
            unwanted targets
        skipped_attributes (list[str]): names of attributes to skip returning
            targets for
    Returns:
        targets (list[Target]): list of targets under attributes not in skipped
            attributes, and for which predicate returns True
    """
    targets = []
    for a in dir(ctx.rule.attr):
        if a.startswith("_") or a in skipped_attributes:
            # Ignore private attributes
            continue
        value = getattr(ctx.rule.attr, a)
        vlist = value if type(value) == type([]) else [value]
        for item in vlist:
            if type(item) == "Target" and predicate(item):
                targets.append(item)
    return targets
