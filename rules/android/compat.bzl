# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http:#www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

"""Adapter shim rules/macros to make custom AOSP rules/providers work nicely with existing rulesets."""

def aosp_cc_library_shared_android_binary_compat(
    name,
    cc_library_shared_target,
    output_so = "",
):
    """Compatibility shim macro to make cc_library_shared integrate with android_binary.
    
    Args:
        name: The output label for macro output
        cc_library_shared_target: The label of the cc_library_shared
        output_so: Optional; the filename to write the output to
    """
    if not output_so:
        output_so = name + ".so"

    # Extract the .so from the cc_library_shared_target
    native.genrule(
        name = name + ".extract",
        srcs = [cc_library_shared_target + ".so"],
        outs = [name + ".extract.so"],
        cmd = "cp $(location " + cc_library_shared_target + ".so) $@",
    )

    native.cc_import(
        name = name,
        shared_library = name + ".extract.so",
    )