def list_to_multiline_string(l):
    if not l:
        return "[]"
    result = "[\n  '"
    result += "',\n  '".join(l)
    result += "',\n]"
    return result


import os
import sys
print("cwd: " + os.getcwd())
print("sys.prefix: " + sys.prefix)
print("sys.exec_prefix: " + sys.exec_prefix)
print("sys.argv: " + str(sys.argv))
print("PYTHONPATH: " + list_to_multiline_string(os.environ["PYTHONPATH"].split(':')))
print("sys.path: " + list_to_multiline_string(sys.path))

import subprocess
subprocess.run("tree")
subprocess.run(["tree", "/ssd/aosp-master/build/bazel/examples/python/library"])

import main2
main2.func_in_main2()

import lib
lib.func_in_lib()
