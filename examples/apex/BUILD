apex(
    name = "com.android.tzdata--android_common_com.android.tzdata_image",
    androidManifest = "//system/timezone/apex:com.android.tzdata-androidManifest",
    certificate = "//system/timezone/apex:com.android.tzdata.certificate",
    defaults = ["com.android.tzdata-defaults"],
    file_contexts = "//system/sepolicy/apex:com.android.tzdata-file_contexts",
    key = "//system/timezone/apex:apex.tzdata.key",
    manifest = "manifest.json",
    min_sdk_version = "30",
    prebuilts = [
        "//system/timezone/output_data:apex_tz_version",
        "//system/timezone/output_data:apex_tzlookup.xml",
        "//system/timezone/output_data:apex_telephonylookup.xml",
        "//system/timezone/output_data:apex_tzdata",
        "//system/timezone/output_data:apex_icu_tzdata.dat",
    ],
    # soong_module_deps = [
    # "//prebuilts/runtime/mainline/tzdata/apex:prebuilt_com.android.tzdata--android_common_com.android.tzdata",
    # "//system/timezone:system_timezone_license",
    # ],
    # soong_module_name = "com.android.tzdata",
    # soong_module_variant = "android_common_com.android.tzdata_image",
    updatable = True,
)
