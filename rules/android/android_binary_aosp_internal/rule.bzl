"""
Copyright (C) 2023 The Android Open Source Project

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
"""

load("@rules_android//rules/android_binary_internal:rule.bzl", "make_rule", "sanitize_attrs")
load("@rules_android//rules:attrs.bzl", _attrs = "attrs")
load("@rules_android//rules/android_binary_internal:attrs.bzl", _BASE_ATTRS = "ATTRS", _DEPS_ALLOW_RULES = "DEPS_ALLOW_RULES", _DEPS_ASPECTS = "DEPS_ASPECTS", _DEPS_PROVIDERS = "DEPS_PROVIDERS", _make_deps = "make_deps")
load(":impl.bzl", "collect_cc_stubs_aspect", _impl = "impl")

def _make_aspects(additional_aspects = []):
    aspects = []
    aspects.extend(_DEPS_ASPECTS)
    aspects.extend(additional_aspects)
    return aspects

DEPS_ASPECTS = _make_aspects(additional_aspects = [collect_cc_stubs_aspect])

_ATTRS = _attrs.add(
    _attrs.replace(
        _BASE_ATTRS,
        deps = _make_deps(_DEPS_ALLOW_RULES, _DEPS_PROVIDERS, DEPS_ASPECTS),
    ),
    dict(
        _product_config_device_abi = attr.label(
            default = Label("//build/bazel/product_config:device_abi"),
            doc = "Implicit attr used to extract target device ABI information (for apk lib naming).",
        ),
    ),
)

android_binary_aosp_internal = make_rule(attrs = _ATTRS, implementation = _impl)

def android_binary_aosp_internal_macro(**attrs):
    """android_binary_internal rule.

    Args:
      **attrs: Rule attributes
    """
    android_binary_aosp_internal(**sanitize_attrs(attrs))
