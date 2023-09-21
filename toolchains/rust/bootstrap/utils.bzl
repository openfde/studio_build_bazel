# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

load("@bazel_skylib//lib:sets.bzl", "sets")
load("@soong_injection//rust_toolchain:constants.bzl", "constants")

# https://github.com/bazelbuild/rules_rust/blob/ca99de8a2eb33882bc7010e19daf9c9cc45f4728/rust/private/rustc.bzl#L959
_global_rustc_flags_set = sets.make(constants.GLOBAL_RUSTC_FLAGS)

# https://github.com/bazelbuild/rules_rust/blob/aa4b3a862a8200c9422b7f7e050b12c7ef2c2a61/rust/private/rustc.bzl#L959
# rules_rust already set `--color=always`
sets.remove(_global_rustc_flags_set, "--color=always")

# (b/301466790): Set linting flags to rustc before checking in BUILD files
sets.insert(_global_rustc_flags_set, "--cap-lints=allow")

# https://android-review.git.corp.google.com/c/platform/build/soong/+/2768553/comment/9fc3d49e_fb9c2904/
# The link flags are injected in Soong code.
# TODO(b/303278009): From Soong, export the link flags to soong_injection and consume them here.
_host_link_flags = ["-lc -lrt -ldl -lpthread -lm -lrt -lunwind"]
_host_rustc_flags = ["-Clink-args={}".format(" ".join(_host_link_flags))]

flags = struct(
    global_rustc_flags = sets.to_list(_global_rustc_flags_set),
    host_rustc_flags = _host_rustc_flags,
)
