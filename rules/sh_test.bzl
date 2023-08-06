load("//build/bazel/rules/tradefed:tradefed.bzl", "TEST_DEP_SUFFIX", "tradefed_test_suite")

8
ShTestInfo = provider(
    "Info needed for sh_Test modules",
    fields = {
        "test_config": "Path to a custom test configuration template",
        "test_config_template": "The name of the test configuration template",
        "auto_gen_config": "Automatically generate test configuration",
    },
)

def sh_test(
        name,
        srcs,
        data = [],
        tags = [],
        test_config = None,
        test_config_template = None,
        auto_gen_config = False,
        template_install_base = None,
        template_configs = [],
        visibility = None,
        **kwargs):
    "Bazel macro to correspond with the sh_test Soong module."

    if not auto_gen_config:
        test_config = None

    test_dep_name = name + TEST_DEP_SUFFIX
    native.sh_test(
        name = test_dep_name,
        srcs = srcs,
        data = data,
        tags = tags + ["manual"],
        **kwargs
    )

    tradefed_test_suite(
        name = name,
        test_dep = test_dep_name,
        test_config = test_config,
        template_configs = template_configs,
        template_test_config = test_config_template,
        template_install_base = template_install_base,
        device_driven_test_config = "//build/make/core:native_test_config_template.xml",
        tags = tags,
        visibility = visibility,
    )
