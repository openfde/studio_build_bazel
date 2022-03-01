# CMD: Returns the modules of type $arg that have property $arg2

def hasPropertyWithName($a):
  map(select(.Name == $a)) |
  length |
  . > 0
;

[.[] |
select(.Type == $arglist | .[0]) |
select(.Module.Android.SetProperties |
    hasPropertyWithName($arglist | .[1])) |
.Name] | unique | sort | .[]
