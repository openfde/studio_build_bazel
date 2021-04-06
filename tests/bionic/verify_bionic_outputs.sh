#!/usr/bin/bash
#
# Copyright 2020 Google Inc. All rights reserved.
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

set -euo pipefail

# --- begin runfiles.bash initialization v2 ---
# Copy-pasted from the Bazel Bash runfiles library v2.
set -uo pipefail; f=bazel_tools/tools/bash/runfiles/runfiles.bash
source "${RUNFILES_DIR:-/dev/null}/$f" 2>/dev/null || \
    source "$(grep -sm1 "^$f " "${RUNFILES_MANIFEST_FILE:-/dev/null}" | cut -f2- -d' ')" 2>/dev/null || \
    source "$0.runfiles/$f" 2>/dev/null || \
    source "$(grep -sm1 "^$f " "$0.runfiles_manifest" | cut -f2- -d' ')" 2>/dev/null || \
    source "$(grep -sm1 "^$f " "$0.exe.runfiles_manifest" | cut -f2- -d' ')" 2>/dev/null || \
    { echo>&2 "ERROR: cannot find $f"; exit 1;  }; f=; set -e
# --- end runfiles.bash initialization v2 ---


# Test that a library is the expected filetype.
function test_filetype() {
    local filepath="$(readlink -f $1)"; shift
    local regex="$1"; shift

    local file_output="$(file "${filepath}")"

    if ! echo "${file_output}" | grep "${regex}"; then
        echo "Wanted ${regex}, but got ${file_output}"
        exit 1
    fi
}

# Test that the shared library contains a symbol
function test_shared_library_symbols() {
    local filepath="$(readlink -f $1)"; shift
    local symbol="$1"; shift

    local nm_output="$(nm -D "${filepath}")"

    if ! echo "${nm_output}" | grep "${symbol}$"; then
        echo "Wanted ${symbol}, but got ${nm_output}"
        exit 1
    fi
}

ld-android-shared="$(rlocation __main__/bionic/linker/libld-android_shared.so)"
ld-android-static="$(rlocation __main__/bionic/linker/libld-android_static.a)"

test_filetype "${ld-android-shared}" "shared object.*dynamically linked"
test_filetype "${ld-android-static}" "current ar archive"

test_shared_library_symbols "${ld-android-shared}" "__internal_linker_error"
test_shared_library_symbols "${ld-android-shared}" "__loader_add_thread_local_dtor"
test_shared_library_symbols "${ld-android-shared}" "__loader_android_create_namespace"
test_shared_library_symbols "${ld-android-shared}" "__loader_android_dlopen_ext"
test_shared_library_symbols "${ld-android-shared}" "__loader_android_dlwarning"
test_shared_library_symbols "${ld-android-shared}" "__loader_android_get_application_target_sdk_version"
test_shared_library_symbols "${ld-android-shared}" "__loader_android_get_exported_namespace"
test_shared_library_symbols "${ld-android-shared}" "__loader_android_get_LD_LIBRARY_PATH"
test_shared_library_symbols "${ld-android-shared}" "__loader_android_init_anonymous_namespace"
test_shared_library_symbols "${ld-android-shared}" "__loader_android_link_namespaces"
test_shared_library_symbols "${ld-android-shared}" "__loader_android_link_namespaces_all_libs"
test_shared_library_symbols "${ld-android-shared}" "__loader_android_set_application_target_sdk_version"
test_shared_library_symbols "${ld-android-shared}" "__loader_android_update_LD_LIBRARY_PATH"
test_shared_library_symbols "${ld-android-shared}" "__loader_cfi_fail"
test_shared_library_symbols "${ld-android-shared}" "__loader_dladdr"
test_shared_library_symbols "${ld-android-shared}" "__loader_dlclose"
test_shared_library_symbols "${ld-android-shared}" "__loader_dlerror"
test_shared_library_symbols "${ld-android-shared}" "__loader_dl_iterate_phdr"
test_shared_library_symbols "${ld-android-shared}" "__loader_dlopen"
test_shared_library_symbols "${ld-android-shared}" "__loader_dlsym"
test_shared_library_symbols "${ld-android-shared}" "__loader_dlvsym"
test_shared_library_symbols "${ld-android-shared}" "__loader_remove_thread_local_dtor"
test_shared_library_symbols "${ld-android-shared}" "__loader_shared_globals"
test_shared_library_symbols "${ld-android-shared}" "_db_dlactivity"
