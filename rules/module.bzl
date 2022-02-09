def is_unqualified_module_name(module):
    return "/" not in module

def src_is_module(s):
    if len(s) <= 1:
        return s

    module = ""
    if s[0] == ":":
        module = s[1:]
        if is_unqualified_module_name(module):
            module = ""
    elif s[0] == "/" and s[1] == "/":
        module = s

    return module
