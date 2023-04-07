echo "Running macro loading tests"

bazel_output=$(mktemp)

packages_dirs=$(ls -d build/bazel/ci/loading_tests/*/)

for dir in $packages_dirs
do
    package=${dir::-1}
    build/bazel/bin/bazel cquery --config=bp2build --output=build //$package:all >& $bazel_output

    expected_output=$(cat $dir/expected_output)
    if [[ "$(cat $bazel_output)" != *"$expected_output"* ]];
    then
        echo "FAIL: ${dir}"
        diff <(cat $bazel_output) <(echo "$expected_output") 
    fi
done

echo "All macro tests passed!"

