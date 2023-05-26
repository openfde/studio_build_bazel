# CMD: Returns modules non-recursively defined under the directory $arg

include "library";

def isBlueprint($p): .Blueprint | index($p) != null
;

def isBlueprintPrefix($p): .Blueprint | endswith($p + "/Android.bp") or endswith($p + "Android.bp")
;

[.[] | select(isBlueprintPrefix($arg))]
