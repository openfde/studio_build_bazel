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
        # HalAudioStreamWorkerTest
        # HelloWorldHostTest
        # NeuralNetworksTest_logtag
        # NeuralNetworksTest_operations
        # NeuralNetworksTest_utils
        # Robolectric_resources_tests_upstream
        # Robolectric_sandbox_tests_upstream
        # Robolectric_utils_tests_upstream
        # android.hardware.audio.common.test.utility_tests
        # android.hardware.biometrics.fingerprint.WorkerThreadTest
        # apexer_test
        # binderRpcWireProtocolTest
        # binderUnitTest
        # binderUtilsHostTest
        # bluetooth-btlinux-hci-test
        # cpu_features-bit_utils_test
        # cts-inputmethodservice-common-host
        # fakeservicemanager_test
        # fastboot_test
        # gtest_isolated_tests
        # libandroidfw_tests
        # libexpectedutils_test
        # libjavacore-unit-tests
        # liblog-host-test
        # liblp_test
        # libprocinfo_test
        # libunwindstack_unit_test
        # libutils_test
        # loganalysis-tests
        # luni-host-tests
        # memunreachable_unit_test
        # minijail0_cli_unittest_gtest
        # nanoapp_chqts_shared_tests
        # power_tests
        # product-config-test
        # run_dex2oat_test
        # syscall_filter_unittest_gtest
        # sysprop_test
        # task_profiles_test
        # trebuchet-core-tests
        # tristate_test
    ],
)
