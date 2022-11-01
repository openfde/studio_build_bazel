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

_ENVIRONMENT_VARIABLES = [
    "WITH_TIDY_FLAGS",
    "DEFAULT_TIDY_HEADER_DIRS",
    "TIDY_TIMEOUT",
]

def _impl(rctx):
    envvar_values = {
        var: rctx.os.environ.get(var)
        for var in _ENVIRONMENT_VARIABLES
    }
    envvars = """envvar_values = {
    %s
}
""" % "\n    ".join([
        '"%s": "%s",' % (var, value)
        for var, value in envvar_values.items()
        if value != None
    ])
    rctx.file("envvars.bzl", envvars)
    rctx.file("BUILD", "")

envvars_repository = repository_rule(
    implementation = _impl,
    local = True,
    environ = _ENVIRONMENT_VARIABLES,
    doc = "This repository rule collects environment variables from the " +
          "system for use as build settings.",
)

def get_envvar_value(envvar_values, var, default):
    """returns the value of the environment variable in the envvar_values map, it it exists

    Args:
        envvar_values (map[str][str]): map of environment varibles to their values
        var (str): name of variable to look for
        default (any): value to return in case environment variable is not found
    Returns:
        value of environment variable, if it exists; or else `default``
    """
    if var in envvar_values:
        return envvar_values[var]
    return default
