echo "Running macro loading tests"


packages_dirs=$(ls -d build/bazel/ci/loading_tests/*/)

for dir in $packages_dirs
do
    expected_output=$(cat $dir/expected_output)
    package=${dir::-1}

    bazel_output=$(mktemp)
    trimmed_output=$(mktemp)

    build/bazel/bin/bazel cquery --config=bp2build --output=build //$package:all &> $bazel_output
    cat "$bazel_output" | grep -v "^#" | grep -v "^\s.generator_" &> $trimmed_output


    if [[ "$(cat $trimmed_output)" != *"$expected_output"* ]];
    then
        echo "FAIL: ${dir}"
        cat $trimmed_output
        echo "does not contain"
        cat $expected_output
        exit 1;
    fi
done

echo "All macro tests passed!"

