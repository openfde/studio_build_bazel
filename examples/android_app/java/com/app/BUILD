# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

load("//build/bazel/rules/android:aar_import.bzl", "aar_import")
load("//build/bazel/rules/android:android_binary.bzl", "android_binary")
load("//build/bazel/rules/android:android_library.bzl", "android_library")
load("//build/bazel/rules/cc:cc_library_shared.bzl", "cc_library_shared")
load("//build/bazel/rules/cc:cc_library_static.bzl", "cc_library_static")

package(default_applicable_licenses = ["//build/soong/licenses:Android-Apache-2.0"])

android_binary(
    name = "app",
    manifest = "AndroidManifest.xml",
    sdk_version = "current",
    target_compatible_with = ["//build/bazel_common_rules/platforms/os:android"],
    deps = [
        ":applib",
        ":jni",
    ],
)

android_binary(
    name = "app-cert-string",
    certificate_name = "platform",
    manifest = "AndroidManifest.xml",
    sdk_version = "current",
    target_compatible_with = ["//build/bazel_common_rules/platforms/os:android"],
    deps = [
        ":applib",
    ],
)

android_binary(
    name = "app-cert-module",
    certificate = "//build/make/target/product/security:aosp-testkey",
    manifest = "AndroidManifest.xml",
    sdk_version = "current",
    target_compatible_with = ["//build/bazel_common_rules/platforms/os:android"],
    deps = [
        ":applib",
    ],
)

android_library(
    name = "applib",
    srcs = [
        "Jni.java",
        "MainActivity.java",
        "some_kotlin.kt",
    ],
    manifest = "AndroidManifest.xml",
    resource_files = glob(["res/**"]),
    sdk_version = "current",
    target_compatible_with = ["//build/bazel_common_rules/platforms/os:android"],
    deps = [
        ":lib",
    ],
)

android_library(
    name = "lib",
    srcs = ["Lib.java"],
    sdk_version = "current",
    target_compatible_with = ["//build/bazel_common_rules/platforms/os:android"],
)

cc_library_shared(
    name = "jni",
    srcs = ["jni.cc"],
    stl = "libc++",
    deps = [":jni_dep"],
)

cc_library_static(
    name = "jni_dep",
    srcs = ["jni_dep.cc"],
    hdrs = ["jni_dep.h"],
    stl = "libc++",
    deps = ["//libnativehelper:jni_headers"],
)

aar_import(
    name = "import",
    aar = "example_lib.aar",
    sdk_version = "32",
    target_compatible_with = ["//build/bazel_common_rules/platforms/os:android"],
)

# This is a minimal app that builds against the NDK
android_binary(
    name = "app_with_sdk_variant_of_jni_deps",
    manifest = "AndroidManifest.xml",
    sdk_version = "current",
    target_compatible_with = ["//build/bazel_common_rules/platforms/os:android"],
    deps = [
        "//external/dexmaker:libdexmakerjvmtiagent",
        "//external/dexmaker:libstaticjvmtiagent",
    ],
)

# A test to verify that ndk libs are not included in an android_app
sh_test(
    name = "no_ndk_libs_in_android_app",
    srcs = ["no_ndk_libs_in_android_app.sh"],
    # SimpleJNI has jni libs that builds against the NDK by setting sdk_version: "current"
    data = ["//development/samples/SimpleJNI"],
)

android_binary(
    name = "app_compile_multilib_both",
    compile_multilib = "both",
    manifest = "AndroidManifest.xml",
    sdk_version = "current",
    target_compatible_with = ["//build/bazel_common_rules/platforms/os:android"],
    deps = [
        "//external/dexmaker:libdexmakerjvmtiagent",
    ],
)

android_binary(
    name = "app_compile_multilib_64",
    compile_multilib = "64",
    manifest = "AndroidManifest.xml",
    sdk_version = "current",
    target_compatible_with = ["//build/bazel_common_rules/platforms/os:android"],
    deps = [
        "//external/dexmaker:libdexmakerjvmtiagent",
    ],
)

android_binary(
    name = "app_compile_multilib_32",
    compile_multilib = "32",
    manifest = "AndroidManifest.xml",
    sdk_version = "current",
    target_compatible_with = ["//build/bazel_common_rules/platforms/os:android"],
    deps = [
        "//external/dexmaker:libdexmakerjvmtiagent",
    ],
)

sh_test(
    name = "test_compile_mulitlib_arm_product",
    srcs = ["test_compile_multilib_shared_lib_bitness.sh"],
    args = [
        # compile_multlib: both in 32-bit devices pulls in 32-bit .so file
        # 64-bit .so file will not be added
        "app_compile_multilib_both",
        "lib/armeabi-v7a/libdexmakerjvmtiagent.so",
        # compile_multlib: 64 in 32-bit devices pulls in 64-bit .so files
        "app_compile_multilib_64",
        "lib/arm64-v8a/libdexmakerjvmtiagent.so",
        # compile_multlib: 32 in 32-bit devices pulls in 32-bit .so files
        "app_compile_multilib_32",
        "lib/armeabi-v7a/libdexmakerjvmtiagent.so",
    ],
    data = [
        ":app_compile_multilib_32",
        ":app_compile_multilib_64",
        ":app_compile_multilib_both",
    ],
    target_compatible_with = [
        "//build/bazel_common_rules/platforms/arch:arm",
        "//build/bazel_common_rules/platforms/os:android",
    ],
)

sh_test(
    name = "test_compile_mulitlib_arm64_product",
    srcs = ["test_compile_multilib_shared_lib_bitness.sh"],
    args = [
        # compile_multlib: both in 64-bit devices pulls in both .so files
        "app_compile_multilib_both",
        "lib/arm64-v8a/libdexmakerjvmtiagent.so,lib/armeabi-v7a/libdexmakerjvmtiagent.so",
        # compile_multlib: 64 in 64-bit devices pulls in 64-bit .so files
        "app_compile_multilib_64",
        "lib/arm64-v8a/libdexmakerjvmtiagent.so",
        # compile_multlib: 32 in 64-bit devices pulls in 32-bit .so files
        "app_compile_multilib_32",
        "lib/armeabi-v7a/libdexmakerjvmtiagent.so",
    ],
    data = [
        ":app_compile_multilib_32",
        ":app_compile_multilib_64",
        ":app_compile_multilib_both",
    ],
    target_compatible_with = [
        "//build/bazel_common_rules/platforms/arch:arm64",
        "//build/bazel_common_rules/platforms/os:android",
    ],
)

sh_test(
    name = "test_compile_mulitlib_x86_product",
    srcs = ["test_compile_multilib_shared_lib_bitness.sh"],
    args = [
        # compile_multlib: both in 32-bit devices pulls in 32-bit .so file
        # 64-bit .so file will not be added
        "app_compile_multilib_both",
        "lib/x86/libdexmakerjvmtiagent.so",
        # compile_multlib: 64 in 32-bit devices pulls in 64-bit .so files
        "app_compile_multilib_64",
        "lib/x86_64/libdexmakerjvmtiagent.so",
        # compile_multlib: 32 in 32-bit devices pulls in 32-bit .so files
        "app_compile_multilib_32",
        "lib/x86/libdexmakerjvmtiagent.so",
    ],
    data = [
        ":app_compile_multilib_32",
        ":app_compile_multilib_64",
        ":app_compile_multilib_both",
    ],
    target_compatible_with = [
        "//build/bazel_common_rules/platforms/arch:x86",
        "//build/bazel_common_rules/platforms/os:android",
    ],
)

sh_test(
    name = "test_compile_mulitlib_x86_64_product",
    srcs = ["test_compile_multilib_shared_lib_bitness.sh"],
    args = [
        # compile_multlib: both in 64-bit devices pulls in both .so files
        "app_compile_multilib_both",
        "lib/x86/libdexmakerjvmtiagent.so,lib/x86_64/libdexmakerjvmtiagent.so",
        # compile_multlib: 64 in 64-bit devices pulls in 64-bit .so files
        "app_compile_multilib_64",
        "lib/x86_64/libdexmakerjvmtiagent.so",
        # compile_multlib: 32 in 64-bit devices pulls in 32-bit .so files
        "app_compile_multilib_32",
        "lib/x86/libdexmakerjvmtiagent.so",
    ],
    data = [
        ":app_compile_multilib_32",
        ":app_compile_multilib_64",
        ":app_compile_multilib_both",
    ],
    target_compatible_with = [
        "//build/bazel_common_rules/platforms/arch:x86_64",
        "//build/bazel_common_rules/platforms/os:android",
    ],
)
