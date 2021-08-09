ApexCcInfo = provider(
    "Info needed to use CC targets in APEXes",
    fields={
        "lib_files": "File references to lib .so files produced by the CC target",
        "lib64_files": "File references to lib64 .so files produced by the CC target",
        "lib_arm_files": "File references to lib/arm .so files produced by the CC target",
    })

def _apex_cc_aspect_impl(target, ctx):
    shared_object_files = []
    for output_file in target[DefaultInfo].files.to_list():
        if output_file.extension == "so":
            shared_object_files.append(output_file)

    return [
        ApexCcInfo(
            # FIXME: Need to differentiate between lib/lib64/lib_arm files somehow...
            lib_files=shared_object_files,
            lib64_files=shared_object_files,
            lib_arm_files=shared_object_files,
        )
    ]

apex_cc_aspect = aspect(
    implementation = _apex_cc_aspect_impl,
)
