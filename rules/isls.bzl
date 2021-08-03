"""Helper functions for macro-inspectable selector lists (ISLs)."""

def iselect(d):
  if type(d) != "dict":
    fail("iselect accepts only dictionary, but was " + str(d))
  return [d]

def expand(isl):
  if isl == None:
    return isl
  result = []
  for v in isl:
    if type(v) == "dict":
      result += select(v)
    else:
      result += [v]
  return result

def pure_values(isl):
  if isl == None:
    return []
  result = []
  for v in isl:
    if type(v) != "dict":
      result += [v]
  return result

def select_maps(isl):
  if isl == None:
    return []
  result = []
  for v in isl:
    if type(v) == "dict":
      result += [v]
  return result

def validate(isl):
  if isl == None:
    return
  if type(isl) != "list":
    fail("invalid ISL " + str(isl))
  for item in isl:
     if type(item) == "dict":
       for k, v in item.items():
         if type(k) != "string":
           fail("invalid ISL " + str(isl))
         if type(v) != "list":
           fail("invalid ISL " + str(isl))
         for subitem in v:
           if type(subitem) != "string":
             fail("invalid ISL " + str(isl))
     elif type(item) != "string":
       fail("invalid ISL " + str(isl))

def with_defaults(isl, defaults_map):
  """Returns the given isl with augmented defaults.

  For each config setting (key) in defaults_map which would otherwise
  have no defined value  in the isl, the returned isl uses the value
  in defaults_map."""

  # If the isl is "None", use all defaults.
  if isl == None:
    result = {k: v for k, v in defaults_map.items()}
    return [result]
  if len(pure_values(isl)) > 0:
    return isl
  selectors = select_maps(isl)
  if len(selectors) == 0:
    # Indicates that the isl is '[]', which explicitly overrides all
    # defaults.
    return isl
  if len(selectors) > 1:
    # Not ideal, but without knowledge of multiple configuration axes, a
    # generic defaulting function becomes quite difficult.
    # This may be handleable with different config settings.
    return isl
  sel = selectors[0]
  # If there's a non-None default specified, defer to that.
  if "//conditions:default" in sel and sel["//conditions:default"] != None:
    return isl

  result = {k: v for k, v in sel.items()}

  for k, v in defaults_map.items():
    if k not in sel:
      result[k] = v
  return [result]

