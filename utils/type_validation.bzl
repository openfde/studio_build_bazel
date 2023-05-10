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

def validate_type(obj, schema):
    stack = []

    def newStackFrame(obj, schema, state):
        stack.append({
            "obj": obj,
            "schema": schema,
            "state": state,
        })

    newStackFrame(obj, schema, "start")
    ret = ""
    for _ in range(1000):
        if not stack:
            break
        frame = stack[-1]
        obj = frame["obj"]
        schema = frame["schema"]
        state = frame["state"]

        if state == "start":
            if schema.get("or", []):
                frame["i"] = 0
                frame["state"] = "or_loop"
                newStackFrame(obj, schema["or"][0], "start")
                continue
            if schema.get("noneable", False):
                if obj == None:
                    ret = ""
                    stack.pop()
                    continue
            ty = schema["type"]
            if type(obj) != ty:
                ret = "Expected %s, got %s" % (ty, type(obj))
                stack.pop()
                continue
            if "len" in schema:
                if ty not in ["string", "bytes", "list"]:
                    fail("'len' is only valid for string, bytes, or list, got: " + ty)
                if not _check_len(obj, schema["len"]):
                    ret = "Expected length %s, got %d" % (schema["len"], len(obj))
                    stack.pop()
                    continue
            if "choices" in schema:
                if ty not in ["string", "int", "float"]:
                    fail("'choices' is only valid for string, int, or float, got: " + ty)
                if obj not in schema["choices"]:
                    ret = "Expected one of %s, got %s" % (schema["choices"], obj)
                    stack.pop()
                    continue
            if "of" in schema:
                if ty != "list":
                    fail("'of' is only valid for lists, got: " + ty)
                if obj:
                    frame["i"] = 0
                    frame["state"] = "of_loop"
                    newStackFrame(obj[0], schema["of"], "start")
                    continue
            if ty == "dict":
                schema_names_keys = bool(schema.get("required_keys", {})) or bool(schema.get("optional_keys", {}))
                schema_enforces_generic_keys = bool(schema.get("keys", {})) or bool(schema.get("values", {}))
                if schema_names_keys and schema_enforces_generic_keys:
                    fail("Only required_keys/optional_keys or keys/values may be used, but not both")
                if schema_names_keys:
                    all_keys = {}
                    done = False
                    for key, subSchema in schema.get("required_keys", {}).items():
                        if key not in obj:
                            ret = "required key '" + key + "' not found"
                            stack.pop()
                            done = True
                            break
                        all_keys[key] = subSchema
                    if done:
                        continue
                    for key, subSchema in schema.get("optional_keys", {}).items():
                        if key in all_keys:
                            fail("A key cannot be both required and optional: " + key)
                        if key in obj:
                            all_keys[key] = subSchema
                    extra_keys = [
                        key
                        for key in obj.keys()
                        if key not in all_keys
                    ]
                    if extra_keys:
                        ret = "keys " + str(extra_keys) + " not allowed, valid keys: " + str(all_keys.keys())
                        stack.pop()
                        continue
                    if all_keys:
                        frame["all_keys"] = all_keys.items()
                        frame["i"] = 0
                        frame["state"] = "dict_individual_keys_loop"
                        k, v = frame["all_keys"][0]
                        newStackFrame(obj[k], v, "start")
                        continue
                elif schema_enforces_generic_keys:
                    frame["items"] = obj.items()
                    if frame["items"]:
                        frame["i"] = 0
                        frame["state"] = "dict_generic_keys_loop"
                        frame["checking_key"] = True
                        continue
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
        elif state == "or_loop":
            if ret != "":
                frame["i"] += 1
                if frame["i"] >= len(schema["or"]):
                    ret = "did not match any schemas in 'or' list, error from last entry: " + ret
                    stack.pop()
                    continue
                else:
                    newStackFrame(obj, schema["or"][frame["i"]], "start")
                    continue
        elif state == "of_loop":
            frame["i"] += 1
            if ret != "" or frame["i"] >= len(obj):
                stack.pop()
                continue
            newStackFrame(obj[frame["i"]], schema["of"], "start")
            continue
        elif state == "dict_individual_keys_loop":
            frame["i"] += 1
            if ret != "" or frame["i"] >= len(frame["all_keys"]):
                stack.pop()
                continue
            k, v = frame["all_keys"][frame["i"]]
            newStackFrame(obj[k], v, "start")
            continue
        elif state == "dict_generic_keys_loop":
            if ret != "" or frame["i"] >= len(frame["items"]):
                stack.pop()
                continue
            k, v = frame["items"][frame["i"]]
            if frame["checking_key"]:
                frame["checking_key"] = False
                newStackFrame(k, schema.get("keys", {}), "start")
                continue
            else:
                frame["checking_key"] = True
                frame["i"] += 1
                print(v, schema.get("values", {}))
                newStackFrame(v, schema.get("values", {}), "start")
                continue

        # by default return success
        ret = ""
        stack.pop()
    if stack:
        fail("Schema validation took too many iterations")
    return ret
