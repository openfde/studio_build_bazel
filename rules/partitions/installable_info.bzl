
InstallableInfo = provider(
    "If a target provides InstallableInfo, it means it can be installed on a partition image.",
    fields = {
        "files": "A dictionary mapping from the path to the file to install to the path it should have in the partition.",
    },
)
