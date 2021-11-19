load(":constants.bzl", "constants")

def variables():
    for variable in constants.SoongConfigBoolVariables.keys() + constants.SoongConfigValueVariables.keys():
        native.constraint_setting(
            name = variable+"_constraint",
        )
        native.constraint_value(
            name = variable,
            constraint_setting = variable+"_constraint",
        )
    for variable, values in constants.SoongConfigStringVariables.items():
        for value in values:
            native.constraint_setting(
                name = variable+"_constraint",
            )
            native.constraint_value(
                name = variable + "__" + value,
                constraint_setting = variable+"_constraint",
            )
