# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#   http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# we might consider using the zip instead of the py_binary
filegroup(
    name = "incremental_build_zip",
    srcs = [":incremental_build"],
    output_group = "python_zip_file",
)

py_binary(
    name = "incremental_build",
    srcs = [
        "cuj_catalog.py",
        "incremental_build.py",
        "perf_metrics.py",
        "ui.py",
        "util.py",
    ],
    python_version = "PY3",
    deps = ["//build/soong/ui/metrics:metrics-py-proto"],
)

py_test(
    name = "incremental_build_test",
    srcs = ["test_*.py"],
    deps = [":incremental_build"],
)
