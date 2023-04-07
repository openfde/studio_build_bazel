
source "build/bazel/ci/shell_tests/utils.sh"

function test_aidl_interface_unordered_versions {
    local -r pkg="${FUNCNAME[0]}"
    mkdir -p "${pkg}"

  cat > "${pkg}/BUILD" <<EOF
load("//build/bazel/rules/aidl:aidl_interface.bzl", "aidl_interface")
aidl_interface(
    name = "foo",
    versions_with_info = [
        {"version": "2"},
        {"version": "1"},
    ],
)
EOF

    build/bazel/bin/bazel cquery "//${pkg}:all" &> $TEST_log
    expect_log "Error in fail: versions should e sorted"
}

test_aidl_interface_unordered_versions


# packages_dirs=$(ls -d build/bazel/ci/loading_tests/*/)



# for dir in $packages_dirs
# do
#     expected_output=$(cat $dir/expected_output)
#     package=${dir::-1}

#     bazel_output=$(mktemp)
#     trimmed_output=$(mktemp)

#     build/bazel/bin/bazel cquery --config=bp2build --output=build //$package:all &> $bazel_output
#     cat "$bazel_output" | grep -v "^#" | grep -v "^\s.generator_" &> $trimmed_output


#     if [[ "$(cat $trimmed_output)" != *"$expected_output"* ]];
#     then
#         echo "FAIL: ${dir}"
#         cat $trimmed_output
#         echo "does not contain"
#         cat $expected_output
#         exit 1;
#     fi
# done

# echo "All macro tests passed!"

