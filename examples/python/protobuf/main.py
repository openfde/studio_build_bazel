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
print("sys.argv: " + str(sys.argv))
print("PYTHONPATH: " + list_to_multiline_string(os.environ["PYTHONPATH"].split(':')))
print("sys.path: " + list_to_multiline_string(sys.path))

import subprocess
subprocess.run("tree")

import main2
main2.func_in_main2()

import test_pb2
import google.protobuf.text_format as text_format

message = test_pb2.ExampleMessage()
message.name = "Test name!"
message.other_field = "asdf"

print(text_format.MessageToString(message))
