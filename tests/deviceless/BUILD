# This test suite aggregates all fully converted deviceless tests in AOSP.
# b test //build/bazel/tests/deviceless
test_suite(
    name = "deviceless",
    target_compatible_with = ["//build/bazel/platforms/os:linux"],
    tests = [
        "//external/bsdiff:bsdiff_unittest",
        "//external/minijail:config_parser_unittest_gtest",
        "//external/minijail:mj_system_unittest_gtest",
        "//external/minijail:mj_util_unittest_gtest",
        "//external/musl:libc_musl_ldso_trampoline_test",
        "//external/scudo:scudo_hooks_unit_tests",
        "//external/selinux/libselinux:libselinux_test",
        "//external/sqlite/android:libsqlite3_phone_number_utils_test",
        # Fails
        # "//frameworks/base/tools/aapt2:aapt2_tests",
        "//hardware/interfaces/audio/aidl/common:libaudioaidlcommon_test",
        "//hardware/interfaces/bluetooth/1.0/default:bluetooth-address-unit-tests",
        "//hardware/interfaces/common/support:libaidlcommonsupport_test",
        "//hardware/interfaces/health/utils/libhealthshim:libhealthshim_test",
        "//hardware/interfaces/neuralnetworks/1.0/utils:neuralnetworks_utils_hal_1_0_test",
        "//hardware/interfaces/neuralnetworks/1.1/utils:neuralnetworks_utils_hal_1_1_test",
        "//hardware/interfaces/neuralnetworks/1.2/utils:neuralnetworks_utils_hal_1_2_test",
        "//hardware/interfaces/neuralnetworks/1.3/utils:neuralnetworks_utils_hal_1_3_test",
        "//hardware/interfaces/neuralnetworks/aidl/utils:neuralnetworks_utils_hal_aidl_test",
        "//hardware/interfaces/neuralnetworks/utils/common:neuralnetworks_utils_hal_common_test",
        "//libnativehelper/tests:libnativehelper_internal_tests",
        "//libnativehelper/tests:libnativehelper_lazy_tests",
        "//libnativehelper/tests:libnativehelper_tests",
        "//packages/modules/Gki/libkver:libkver_test",
        "//packages/modules/NeuralNetworks/driver/cache/BlobCache:BlobCache_test",
        "//packages/modules/adb:adb_test",
        "//system/core/libcrypto_utils/tests:libcrypto_utils_test",
        "//system/core/libcutils:libcutils_test",
        "//system/core/property_service/libpropertyinfoserializer:propertyinfoserializer_tests",
        "//system/libbase:libbase_result_constraint_test",
        # Fails
        # "//system/libbase:libbase_test",
        "//system/libbase:libbase_tidy_test",
        "//system/logging/logd:logd-unit-tests",
        "//system/media/audio_utils/tests:balance_tests",
        "//system/media/audio_utils/tests:biquad_filter_tests",
        "//system/media/audio_utils/tests:channelmix_tests",
        "//system/media/audio_utils/tests:channels_tests",
        "//system/media/audio_utils/tests:errorlog_tests",
        "//system/media/audio_utils/tests:fdtostring_tests",
        "//system/media/audio_utils/tests:format_tests",
        "//system/media/audio_utils/tests:hal_smoothness_tests",
        "//system/media/audio_utils/tests:intrinsic_tests",
        "//system/media/audio_utils/tests:powerlog_tests",
        "//system/media/audio_utils/tests:primitives_tests",
        "//system/media/audio_utils/tests:sample_tests",
        "//system/media/audio_utils/tests:simplelog_tests",
        "//system/media/audio_utils/tests:spatializer_utils_tests",
        "//system/media/audio_utils/tests:spdif_tests",
        "//system/media/audio_utils/tests:statistics_tests",
        "//system/media/audio_utils/tests:string_tests",
        "//system/media/audio_utils/tests:timestampverifier_tests",
        "//system/media/audio_utils/tests:variadic_tests",
        # These tests are 100% converted, but not allowlisted.
        # HalAudioStreamWorkerTest is not converted to Bazel.
        # HelloWorldHostTest is not converted to Bazel.
        # NeuralNetworksTest_logtag is not converted to Bazel.
        # NeuralNetworksTest_operations is not converted to Bazel.
        # NeuralNetworksTest_utils is not converted to Bazel.
        # Robolectric_resources_tests_upstream is not converted to Bazel.
        # Robolectric_sandbox_tests_upstream is not converted to Bazel.
        # Robolectric_utils_tests_upstream is not converted to Bazel.
        # android.hardware.audio.common.test.utility_tests is not converted to Bazel.
        # android.hardware.biometrics.fingerprint.WorkerThreadTest is not converted to Bazel.
        # apexer_test is not converted to Bazel.
        # binderRpcWireProtocolTest is not converted to Bazel.
        # binderUnitTest is not converted to Bazel.
        # binderUtilsHostTest is not converted to Bazel.
        # bluetooth-btlinux-hci-test is not converted to Bazel.
        # cpu_features-bit_utils_test is not converted to Bazel.
        # cts-inputmethodservice-common-host is not converted to Bazel.
        # fakeservicemanager_test is not converted to Bazel.
        # fastboot_test is not converted to Bazel.
        # gtest_isolated_tests is not converted to Bazel.
        # libandroidfw_tests is not converted to Bazel.
        # libexpectedutils_test is not converted to Bazel.
        # libjavacore-unit-tests is not converted to Bazel.
        # liblog-host-test is not converted to Bazel.
        # liblp_test is not converted to Bazel.
        # libprocinfo_test is not converted to Bazel.
        # libunwindstack_unit_test is not converted to Bazel.
        # libutils_test is not converted to Bazel.
        # loganalysis-tests is not converted to Bazel.
        # luni-host-tests is not converted to Bazel.
        # memunreachable_unit_test is not converted to Bazel.
        # minijail0_cli_unittest_gtest is not converted to Bazel.
        # nanoapp_chqts_shared_tests is not converted to Bazel.
        # power_tests is not converted to Bazel.
        # product-config-test is not converted to Bazel.
        # run_dex2oat_test is not converted to Bazel.
        # syscall_filter_unittest_gtest is not converted to Bazel.
        # sysprop_test is not converted to Bazel.
        # task_profiles_test is not converted to Bazel.
        # trebuchet-core-tests is not converted to Bazel.
        # tristate_test is not converted to Bazel.
    ],
)
