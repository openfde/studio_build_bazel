"""Macros to generate constraint settings and values for Soong variables."""

load("@bazel_skylib//lib:selects.bzl", "selects")
load(":constants.bzl", "constants")

def soong_config_variables(bool_vars, value_vars, string_vars):
    for variable in bool_vars.keys() + value_vars.keys():
        variable = variable.lower()
        native.constraint_setting(
            name = variable + "_constraint",
        )
        native.constraint_value(
            name = variable,
            constraint_setting = variable + "_constraint",
        )

        # These config settings combine the soong config variable with architecture,
        # so that when a user has a build file like:
        # my_soong_config_module {
        #     name: "foo",
        #     target: {
        #         android: {
        #             cflags: ["-DART_TARGET"],
        #         },
        #     },
        #     soong_config_variables: {
        #         my_soong_config_var: {
        #             target: {
        #                 android: {
        #                     cflags: ["-DART_TARGET_LINUX"],
        #                 },
        #             },
        #             conditions_default: {
        #                 target: {
        #                     android: {
        #                         cflags: ["-DART_TARGET_ANDROID"],
        #                     },
        #                 },
        #             },
        #         },
        #     },
        # }
        #
        # We emit something like:
        #
        # cflags = select({
        #       TODO DO NOT SUBMIT
        # }),
        for arch, archConstraint in constants.ArchVariantToConstraints.items():
            selects.config_setting_group(
                name = variable + "__" + arch,
                match_all = [
                    ":" + variable,
                    archConstraint,
                ],
            )

    for variable, choices in string_vars.items():
        for choice in choices + ["conditions_default"]:
            var_with_choice = (variable + "__" + choice).lower()
            native.constraint_setting(
                name = var_with_choice + "_constraint",
            )
            native.constraint_value(
                name = var_with_choice,
                constraint_setting = var_with_choice + "_constraint",
            )

            # See the comment about these arch config settings in the non-string section above
            for arch, archConstraint in constants.ArchVariantToConstraints.items():
                selects.config_setting_group(
                    name = var_with_choice + "__" + arch,
                    match_all = [
                        ":" + var_with_choice,
                        archConstraint,
                    ],
                )
