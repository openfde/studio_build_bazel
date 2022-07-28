load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

def check_arg_value(env, actual_args, arg_name, validation_func):
    found_arg = False
    for i in range(len(actual_args))[1:]:
        if actual_args[i] == arg_name:
            validation_func(env, actual_args[i + 1])
            found_arg = True
    asserts.true(
        env,
        found_arg,
        ("%s argument not found in command for target foo. Actual list: " +
         "%s") % (arg_name, actual_args),
    )
