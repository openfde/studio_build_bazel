# Copyright (C) 2022 The Android Open Source Project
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
load("@bazel_skylib//lib:paths.bzl", "paths")

def _make_vars_to_starlark(txt):
    lines = []
    for l in txt.split("\n"):
        l = l.strip()
        if not l or l.startswith("$"):
            continue
        parts = l.split(":=", 1)
        parts[0] = parts[0].strip().replace('"', '\\"')
        parts[1] = parts[1].strip().replace("\\", "\\\\")
        parts[1] = parts[1].strip().replace('"', '\\"')
        lines.append(parts)

    return """product_config = {
    %s
}
""" % "\n    ".join(['"' + x[0] + '": "' + x[1] + '",' for x in lines])

def prepare_out_dir(rctx):
    workspace_root = str(rctx.workspace_root)
    output_file = rctx.path("out/rbc_variable_dump.txt")

    env = {
        "OUT_DIR": str(rctx.path("out")),
        "TMPDIR": str(rctx.path("tmp")),
        "BUILD_DATETIME_FILE": str(rctx.path("out/build_date.txt")),
        "CALLED_FROM_SETUP": "true",
        "TARGET_PRODUCT": rctx.os.environ.get("TARGET_PRODUCT", "aosp_arm"),
        "TARGET_BUILD_VARIANT": rctx.os.environ.get("TARGET_BUILD_VARIANT", "eng"),
        "RBC_DUMP_CONFIG_FILE": str(output_file),
    }

    res = rctx.execute(["mkdir", str(output_file.dirname)])
    if res.return_code != 0:
        fail("mkdir " + str(output_file.dirname) + " failed to run\n" + res.stderr)

    # TODO(b/247773786) Run a dumpvars-mode step to trigger soong_ui's Finder to
    # generate AndroidProducts.mk.list for this repo rule context.
    #
    # Otherwise the available products are the only ones listed in
    # $(SRC_TARGET_DIR)/products/AndroidProducts.mk, and ones like aosp_barbet
    # aren't discoverable.
    #
    # https://cs.android.com/android/platform/superproject/+/master:build/make/target/product/AndroidProducts.mk?q=product%2FAndroidProducts.mk
    #
    # We can optimize this by adding a soong_ui mode that just runs finder.
    res = rctx.execute(["mkdir", "tmp"])  # needed by soong_ui.bash step
    res = rctx.execute([
        "build/soong/soong_ui.bash",
        "--dumpvars-mode",
        "--vars",
        "TARGET_PRODUCT",
    ], environment = env, working_directory = workspace_root)
    if res.return_code != 0:
        fail(res.stderr)

def load_product_config(rctx, product, variant):
    workspace_root = str(rctx.workspace_root)

    res = rctx.execute([
        "prebuilts/build-tools/linux-x86/bin/ckati",
        "-f",
        "build/make/core/config.mk",
    ], environment = {
        "OUT_DIR": str(rctx.path("out")),
        "TMPDIR": str(rctx.path("tmp")),
        "BUILD_DATETIME_FILE": str(rctx.path("out/build_date.txt")),
        "CALLED_FROM_SETUP": "true",
        "TARGET_PRODUCT": product,
        "TARGET_BUILD_VARIANT": variant,
        "WRITE_SOONG_VARIABLES": "true",
    }, working_directory = workspace_root)
    if res.return_code != 0:
        fail("ckati -f config.mk failed to run\n" + res.stderr)

    output_file = rctx.path("out/soong/soong.variables")
    res = rctx.execute(["cat", str(output_file)])
    if res.return_code != 0:
        fail("cat " + str(output_file) + " failed to run\n" + res.stderr)

    output_bzl_file = "product/%s-%s/soong.variables.bzl" % (product, variant)
    rctx.file(output_bzl_file, 'variables = json.decode("""\n%s\n""")' % res.stdout.replace("\\", "\\\\"), executable = False)
    return output_bzl_file

def _impl(rctx):
    rctx.report_progress("Running product config repository rule")
    prepare_out_dir(rctx)

    lunched_product = rctx.os.environ.get("TARGET_PRODUCT")
    lunched_variant = rctx.os.environ.get("TARGET_BUILD_VARIANT", "eng")

    products = [
        ("aosp_arm64", lunched_variant),
        ("sdk_phone_x86_64", lunched_variant),

        # TODO: these products are only in internal master, we should open source them
        # because we need them for aab builds. The products above are not really neccessary
        # and are just used to ensure this works while we don't have the mainline module products
        #("mainline_modules_arm", lunched_variant),
        #("mainline_modules_arm64", lunched_variant),
        #("mainline_modules_x86", lunched_variant),
        #("mainline_modules_x86_64", lunched_variant),
    ]

    if lunched_product:
        found = False
        for product, _ in products:
            if product == lunched_product:
                found = True
                break
        if not found:
            products.append(lunched_product, lunched_variant)

    files_to_export = []
    for product, variant in products:
        rctx.report_progress("Running product config for product %s-%s" % (product, variant))
        product_config_file = load_product_config(rctx, product, variant)
        rctx.file(
            "product/%s-%s/transition.bzl" % (product, variant),
            rctx.read(rctx.path(rctx.attr._transition_bzl)).replace("{{PRODUCT}}", product).replace("{{VARIANT}}", variant),
            executable = False,
        )
        rctx.file(
            "product/%s-%s/BUILD" % (product, variant),
            """
load(":soong.variables.bzl", _product_vars = "variables")
load("@//build/bazel/product_config:utils.bzl", "variables_to_constraints")

platform(
    name = "{product}-{variant}",
    constraint_values = variables_to_constraints(_product_vars),
)
""".format(product = product, variant = variant),
            executable = False,
        )
        print("product/%s-%s/transition.bzl" % (product, variant))

    build_file_contents = ("""
exports_files([
    %s
])
""" % ",\n    ".join(files_to_export))
    rctx.file("BUILD", build_file_contents, executable = False)
    rctx.file("product_config.bzl", """
ProductVariableProvider = provider(fields = ["value"])

alias(
    name = "product_config",
    actual = select({
        %s
    })
)
""" % "\n        ".join([
        "\"@product_config//product/{product}-{variant}\": \"@product_config//product/{product}-{variant}:product_config\"".format(product = product, variant = variant)
        for product, variant in products
    ]), executable = False)

product_config = repository_rule(
    implementation = _impl,
    local = True,
    environ = ["TARGET_PRODUCT", "TARGET_BUILD_VARIANT", "BAZEL_RERUN_PRODUCT_CONFIG"],
    attrs = {
        "_transition_bzl": attr.label(default = "//build/bazel/product_config:transition.bzl", allow_single_file = True),
    },
)
