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

AndroidAppCertificateInfo = provider(
    "Info needed for Android app certificates",
    fields = {
        "pem": "Certificate .pem file",
        "pk8": "Certificate .pk8 file",
        "keystore": "Certificate .keystore file",
    },
)

def _pk8_to_private_pem(ctx, openssl, pk8_file):
    inputs = depset(direct = [pk8_file])

    private_pem_name = paths.replace_extension(pk8_file.basename, ".priv-pem")
    output = ctx.actions.declare_file(private_pem_name, sibling=pk8_file)

    args = ctx.actions.args()
    args.add("pkcs8")
    args.add_all(["-in", pk8_file])
    args.add_all(["-inform", "DER"])
    args.add_all(["-outform", "PEM"])
    args.add_all(["-out", private_pem_name])
    args.add("-nocrypt")

    ctx.actions.run(
        inputs = inputs,
        executable = openssl,
        outputs = [output],
        arguments = [args],
        mnemonic = "CreatePrivPEM",
    )

    return output

def _pem_to_pk12(ctx, openssl, pem, private_pem):
    inputs = depset(direct = [
        pem,
        private_pem,
    ])

    pk12_file_name = paths.replace_extension(private_pem.basename, ".pk12")
    output = ctx.actions.declare_file(pk12_file_name, sibling=pem)

    args = ctx.actions.args()
    args.add("pkcs12")
    args.add("-export")
    args.add_all(["-in", pem])
    args.add_all(["-inkey", private_pem])
    args.add_all(["-out", pk12_file_name])
    args.add_all(["-name", "android"])

    ctx.actions.run(
        inputs = inputs,
        executable = openssl,
        outputs = [output],
        arguments = [args],
        mnemonic = "CreatePK12",
    )

    return output

def _pk12_to_keystore(ctx, keytool, pk12_file):
    inputs = depset(direct = [pk12_file])

    keystore_name = paths.replace_extension(pk12_file.basename, ".keystore")
    output = ctx.actions.declare_file(keystore_name, sibling=pk12_file)

    args = ctx.actions.args()
    args.add("-importkeystore")
    args.add_all(["-destkeystore", keystore_name])
    args.add_all(["-srckeystore", pk12_file])
    args.add_all(["-srcstoretype", "PKCS12"])
    args.add_all(["-srcstorepass", "android"])
    args.add_all(["-alias", "android"])

    ctx.actions.run(
        inputs = inputs,
        executable = keytool,
        outputs = [output],
        arguments = [args],
        mnemonic = "CreateKeystore",
    )

    return output

def _android_app_certificate_rule_impl(ctx):
    openssl = ctx.executable._openssl
    private_pem = _pk8_to_private_pem(ctx, openssl, ctx.file.pk8)
    pk12_file = _pem_to_pk12(ctx, openssl, ctx.file.pem, private_pem)
    keystore = _pk12_to_keystore(ctx, ctx.executable._keytool, pk12_file)

    return [
        AndroidAppCertificateInfo(
            pem = ctx.file.pem,
            pk8 = ctx.file.pk8,
            keystore = keystore,
        ),
        DefaultInfo(files = depset(direct = [keystore]))
    ]

_android_app_certificate = rule(
    implementation = _android_app_certificate_rule_impl,
    attrs = {
        "pem": attr.label(mandatory = True, allow_single_file = [".pem"]),
        "pk8": attr.label(mandatory = True, allow_single_file = [".pk8"]),
        "_openssl": attr.label(
            default = Label("//external/boringssl:bssl"),
            executable = True,
            cfg = "exec",
            doc = "An OpenSSL compatible tool."
        ),
        "_keytool": attr.label(
            default = Label("//prebuilts/jdk/jdk11:linux-x86/bin/keytool"),
            allow_single_file = True,
            executable = True,
            cfg = "exec",
            doc = "The keytool binary."
        ),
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
