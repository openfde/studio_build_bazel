# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

def _check_len(obj, length):
    if length.startswith("<="):
        return len(obj) <= int(length[2:])
    if length.startswith(">="):
        return len(obj) >= int(length[2:])
    l = int(length[1:])
    if length[0] == "=":
        return len(obj) == l
    if length[0] == "<":
        return len(obj) < l
    if length[0] == ">":
        return len(obj) > l
    fail("Unexpected length format")

def _check_type(obj, ty):
    if type(obj) != ty:
        fail("Expected %s, got %s" % (ty, type(obj)))

def validate_type(obj, schema):
    stack = [{
        "obj": obj,
        "schema": schema,
        "state": "start",
    }]
    ret = ""
    for _ in range(1000):
        frame = stack[-1]
        obj = frame["obj"]
        schema = frame["schema"]
        state = frame["state"]

        if state == "start":
            if schema.get("noneable", False):
                if obj is None:
                    ret = ""
                    continue
            ty = schema["type"]
            if type(obj) != ty:
                ret = "Expected %s, got %s" % (ty, type(obj))
                stack.pop()
                continue
            if ty in ["string", "bytes", "list"]:
                if "len" in schema:
                    if not _check_len(obj, schema["len"]):
                        ret = "Expected length %s, got %d" % (schema["len"], len(obj))
                        stack.pop()
                        continue
            if ty in ["string", "int", "float"]:
                if "choices" in schema:
                    if obj not in schema["choices"]:
                        ret = "Expected one of %s, got %s" % (schema["choices"], obj)
                        stack.pop()
                        continue
            if ty == "list":
                if "of" in schema:
                    if obj:
                        stack.push(struct(obj = obj[0], schema = schema["of"], state='oflist', i=1))
            if ty == "dict":
                for keyName, subSchema in schema.get("required_keys", {}).items():
                    if keyName not in obj:
                        fail("Expected key %s to exist, but it did not" % keyName)
                    stack.push((obj[keyName], subSchema))
                for keyName, subSchema in schema.get("optional_keys", {}).items():
                    if keyName in obj:
                        stack.push((obj[keyName], subSchema))
                extra_keys = [
                    key
                    for key in obj.keys()
                    if key not in schema.get("required_keys", {}).keys() and key not in schema.get("optional_keys", {}).keys()
                ]
                if extra_keys:
                    fail("Extra keys found in dictionary: %s" % extra_keys)
            if ty == "struct":
                for fieldName, subSchema in schema.get("required_fields", {}).items():
                    if not hasattr(obj, fieldName):
                        fail("Expected field %s to exist, but it did not" % fieldName)
                    stack.push((getattr(obj, fieldName), subSchema))
                for fieldName, subSchema in schema.get("optional_fields", {}).items():
                    if hasattr(obj, fieldName):
                        stack.push((getattr(obj, fieldName), subSchema))
                extra_fields = [
                    field
                    for field in dir(obj)
                    if field not in schema.get("required_fields", {}).keys() and field not in schema.get("optional_fields", {}).keys()
                ]
                if extra_fields:
                    fail("Extra fields found in struct: %s" % extra_fields)
        elif state == "oflist":
            if not ret[0]:
                continue
            if frame.i < len(obj):
                stack.push(struct(obj = obj[0], schema = schema, state='oflist', i=frame.i+1))
                continue

            else:
                fail("Unknown state")
    if stack:
        fail("Schema validation took too many iterations")
    return (ret == "", ret)








