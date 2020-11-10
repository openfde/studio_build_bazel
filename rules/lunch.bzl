_CAPTURED_ENV_VARS = [
    "PWD",
    "TARGET_PRODUCT",
    "TARGET_BUILD_VARIANT",
    "ABSOLUTE_OUT_DIR",
    "KATI_PACKAGE_SUFFIX",
    "KATI_BUILD_SUFFIX",
]

_ALLOWED_SPECIAL_CHARACTERS = [
    "/",
    "_",
    "-",
    "'",
]

# Since we write the env var value literally into a .bzl file, ensure that the string
# does not contain special characters like '"', '\n' and '\'. Use an allowlist approach
# and check that the remaining string is alphanumeric.
def _validate_env_value(env_var, env_value):
    if env_value == None:
        fail("The env var " + env_var + " is not defined.")

    for allowed_char in _ALLOWED_SPECIAL_CHARACTERS:
        env_value = env_value.replace(allowed_char, "")
    if not env_value.isalnum():
        fail("The value of " +
             env_var +
             " can only consist of alphanumeric and " +
             _ALLOWED_SPECIAL_CHARACTERS +
             " characters: " +
             str(env_value))

def _lunch_impl(rctx):
    env_vars = {}
    for env_var in _CAPTURED_ENV_VARS:
        env_value = rctx.os.environ.get(env_var)
        _validate_env_value(env_var, env_value)
        env_vars[env_var] = env_value

    # Set by ui/build/kati.go when generating Ninja from Kati.
    kati_build_suffix = env_vars["KATI_BUILD_SUFFIX"]
    kati_package_suffix = env_vars["KATI_PACKAGE_SUFFIX"]
    env_vars["KATI_NINJA"] = "build" + kati_build_suffix + ".ninja"
    env_vars["PACKAGE_NINJA"] = "build" +  kati_package_suffix + ".ninja"
    env_vars["COMBINED_NINJA"] = "combined" + kati_build_suffix + ".ninja"

    rctx.file("BUILD.bazel", """
exports_files(["env.bzl"])
""")

    # Re-export captured environment variables in a .bzl file.
    rctx.file("env.bzl", "\n".join([
        item[0] + " = \"" + str(item[1]) + "\""
        for item in env_vars.items()
    ]))

_lunch = repository_rule(
    implementation = _lunch_impl,
    configure = True,
    environ = _CAPTURED_ENV_VARS,
    doc = "A repository rule to capture environment variables based on the lunch choice.",
)

def lunch():
    # Hardcode repository name to @lunch.
    _lunch(name = "lunch")
