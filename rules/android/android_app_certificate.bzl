"""
Copyright (C) 2021 The Android Open Source Project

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
load("@soong_injection//product_config:product_variables.bzl", "product_vars")

AndroidAppCertificateInfo = provider(
    "Info needed for Android app certificates",
    fields = {
        "pem": "Certificate .pem file",
        "pk8": "Certificate .pk8 file",
    },
)

def _android_app_certificate_rule_impl(ctx):
    return [
        AndroidAppCertificateInfo(pem = ctx.file.pem, pk8 = ctx.file.pk8),
    ]

_android_app_certificate = rule(
    implementation = _android_app_certificate_rule_impl,
    attrs = {
        "pem": attr.label(mandatory = True, allow_single_file = [".pem"]),
        "pk8": attr.label(mandatory = True, allow_single_file = [".pk8"]),
    },
)

def android_app_certificate(
        name,
        certificate,
        **kwargs):
    "Bazel macro to correspond with the Android app certificate Soong module."

    _android_app_certificate(
        name = name,
        pem = certificate + ".x509.pem",
        pk8 = certificate + ".pk8",
        **kwargs
    )

def _default_cert_prod_var():
    return product_vars.get("DefaultAppCertificate")

def _default_app_certificate_package():
    default_cert = _default_cert_prod_var()
    if default_cert:
        return "//" + paths.dirname(default_cert)

    # if product variable is not set, default to Soong default:
    return "//build/make/target/product/security"

def _default_app_certificate():
    default_cert = _default_cert_prod_var()
    if default_cert:
        return default_cert
    return _default_app_certificate_package() + ":testkey"

def android_app_certificate_with_default_cert(name, cert_name = None):
    if cert_name:
        # if a specific certificate name is given, check the default directory
        # for that certificate
        certificate = _default_app_certificate_package() + ":" + cert_name
    else:
        certificate = _default_app_certificate()

    android_app_certificate(
        name = name,
        certificate = certificate,
    )
