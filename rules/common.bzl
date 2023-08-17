# Copyright (C) 2022 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

def get_dep_targets(attrs, *, predicate = lambda _: True):
    """get_dep_targets returns all targets listed in the current rule's attributes

    Args:
        attrs (dict[str, attr]): dictionary containing the rule's attributes.
            This may come from `ctx.attr` if called from a rule, or
            `ctx.rule.attr` if called from an aspect.
        predicate (function(Target) -> bool): a function used to filter out
            unwanted targets; if predicate(target) == False, then do not include
            target
    Returns:
        targets (dict[str, list[Target]]): map of attr to list of Targets for which
            predicate returns True
    """
    targets = {}
    for a in dir(attrs):
        if a.startswith("_"):
            # Ignore private attributes
            continue
        targets[a] = []
        value = getattr(attrs, a)
        vlist = value if type(value) == type([]) else [value]
        for item in vlist:
            if type(item) == "Target" and predicate(item):
                targets[a].append(item)
    return targets

_BP2BUILD_LABEL_SUFFIXES = [
    # cc rules
    "_bp2build_cc_library_static",
    "_cc_proto_lite",
    "_aidl_code_gen",
    "_cc_aidl_library",
]

def strip_bp2build_label_suffix(name):
    for suffix in _BP2BUILD_LABEL_SUFFIXES:
        name = name.removesuffix(suffix)
    return name

DEVICELESS_TEST_CONFIG = "deviceless_test_config"
DEVICE_DRIVEN_TEST_CONFIG = "device_driven_test_config"
HOST_DRIVEN_DEVICE_TEST_CONFIG = "host_driven_device_test_config"

def get_default_test_configs(
        runs_on,
        deviceless_on_host,
        default_test_configs):
    if not runs_on:
        fail("'runs_on' attribute must be specified")
    if [p for p in runs_on if p not in ["device", "host"]]:
        fail("Invalid value in 'runs_on' attribute: has to be 'device' and/or 'host'.")
    if not deviceless_on_host and "device" in runs_on and "host" in runs_on:
        fail("A test that can run on both host and device must be a deviceless test when running on host.")

    if "host" not in runs_on or deviceless_on_host:
        default_test_configs[HOST_DRIVEN_DEVICE_TEST_CONFIG] = None
    if "host" not in runs_on or not deviceless_on_host:
        default_test_configs[DEVICELESS_TEST_CONFIG] = None
    if "device" not in runs_on:
        default_test_configs[DEVICE_DRIVEN_TEST_CONFIG] = None

    return default_test_configs
