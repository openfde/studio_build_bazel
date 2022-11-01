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
]

def _impl(rctx):
    envvar_values = {
        var: rctx.os.environ.get(var)
        for var in _ENVIRONMENT_VARIABLES
    }
    envvars = """envvar_values = {
    %s
}
""" % "\n    ".join(['"' + var + '": "' + str(value) + '",' for var, value in envvar_values.items()])
    rctx.file("envvars.bzl", envvars)
    rctx.file("BUILD", "")

envvars_repository = repository_rule(
    implementation = _impl,
    local = True,
    environ = _ENVIRONMENT_VARIABLES,
    doc = "This repository rule collects environment variables from the " +
          "system for use as build settings.",
)

def is_env_true(envvar):
    return envvar in ["1", "y", "yes", "on", "true"]
