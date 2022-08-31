
# find all BUILD.expected files
expected_BUILD_paths=(`find build/bazel -name "*BUILD.expected"`)

for expected_BUILD_path in "${expected_BUILD_paths[@]}"
do :
    package_dir=${expected_BUILD_path%/*}
    generated_BUILD=$(
        build/bazel/bin/bazel query --config=bp2build //$package_dir:all --output build |
        grep -v "^#" | # strip comments
        grep -v "^\s.generator_" # strip irrelevant attributes
    )
    expected_BUILD=$(cat $expected_BUILD_path)
    if [ "$generated_BUILD" != "$expected_BUILD" ]
    then    
        echo "Expanded ${package_dir}/BUILD doesn't match ${expected_BUILD_path}"
        diff <(echo "$generated_BUILD") <(echo "$expected_BUILD")
    fi
done
