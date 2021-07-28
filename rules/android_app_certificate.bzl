AndroidAppCertificateInfo = provider(
    "Info needed for Android app certificates",
    fields={
        "pem": "Path of the certificate pem file",
        "pk8": "Path of the certificate pk8 file",
    })

def _android_app_certificate_rule_impl(ctx):
    return [
        AndroidAppCertificateInfo(pem = ctx.attr.certificate + ".x509.pem", pk8 = ctx.attr.certificate + ".pk8")
    ]

_android_app_certificate = rule(
    implementation = _android_app_certificate_rule_impl,
    attrs = {
        "certificate": attr.string(mandatory = True),
    },
)

def android_app_certificate(
    name,
    certificate,
    **kwargs):
    "Bazel macro to correspond with the Android app certificate Soong module."

    _android_app_certificate(
        name = name,
        certificate = certificate,
        **kwargs,
    )
