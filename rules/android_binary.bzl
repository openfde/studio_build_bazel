"""
Copyright (C) 2022 The Android Open Source Project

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

load("@bazel_skylib//lib:paths.bzl", "paths")
load("@rules_android//rules:rules.bzl", _android_binary = "android_binary")
load("@soong_injection//product_config:product_variables.bzl", "product_vars")

load("android_app_certificate.bzl", "android_app_certificate")
load("android_app_keystore.bzl", "android_app_keystore", "AndroidAppKeystoreInfo")


def _default_cert_prod_var():
    return product_vars["DefaultAppCertificate"]

def _default_app_certificate_dir():
    default_cert = _default_cert_prod_var()
    if default_cert != "":
        return "//" + paths.dirname(default_cert)

    # if product variable is not set, default to Soong default:
    return "//build/make/target/product/security"

def _default_app_certificate():
    default_cert = _default_cert_prod_var()
    if default_cert != "":
        return default_cert
    return _default_app_certificate_dir() + ":testkey"

def _certificate_keystore_source_impl(ctx):
    keystore = ctx.attr.src[AndroidAppKeystoreInfo].keystore
    return [
        DefaultInfo(files = depset(direct = [keystore])),
    ]

_certificate_keystore_source = rule(
    implementation = _certificate_keystore_source_impl,
    attrs = {
        "src": attr.label(
            providers = [AndroidAppKeystoreInfo],
        ),
    },
)

def _android_app_certificate_with_default_cert(
        name,
        cert_name,
        **kwargs):

    if cert_name == "":
        certificate = _default_app_certificate()
    else:
        # if a specific certificate name is given, check the default directory
        # for that certificate
        certificate = _default_app_certificate_dir() + ":" + cert_name

    android_app_certificate(
        name = name,
        certificate = certificate,
    )

def android_binary(
        name,
        certificate = None,
        certificate_string = None,
        **kwargs):
    """Bazel macro to find and create a keystore to use for debug_signing_keys
       with @rules_android android_binary.

    This module emulates the Soong behavior which allows a developer to specify
    a specific module name for the android_app_certificate or the name of a
    .pk8/.pem key/certificate pair in a directory specified by the
    DefaultAppCertificate product variable. In the case that just the name of
    a key pair is given, we create an android_app_certificate target with
    the specified key pair.

    Arguments:
        certificate: Bazel target
        certificate_string: string, name of private key file in default certificate directory
    """


    if certificate and certificate_string:
        fail("cannot define certificate module and certificate string")

    if certificate_string:
        app_cert_name = name + "_app_certificate"
        _android_app_certificate_with_default_cert(app_cert_name, certificate_string)
        certificate = ":" + app_cert_name

    app_keystore_name = name + "_keystore"
    android_app_keystore(
        name = app_keystore_name,
        certificate = certificate
    )

    debug_signing_keys = [app_keystore_name]
    if "debug_signing_keys" in kwargs:
        debug_signing_keys.extend(kwargs["debug_signing_keys"])
        kwargs.pop("debug_signing_keys")

    _android_binary(
        name = name,
        debug_signing_keys = debug_signing_keys,
        **kwargs
    )
