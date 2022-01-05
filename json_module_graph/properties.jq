# CMD: Returns the names of properties used by $arg

[.[] |
  select (.Name == $arg) |
  .Module.Android.used_props |
  map(.Name)] |
  flatten | unique | sort
