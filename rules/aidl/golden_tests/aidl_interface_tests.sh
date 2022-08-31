set -o pipefail

# helpers
function fail {
  echo -e "\e[91;1mFAILED:\e[0m" "$*"
  exit 1
}

TOP="/usr/local/google/home/vinhdaitran/aosp-master-with-phones"
source $TOP/build/envsetup.sh

# Checking generated bazel query result with "--output build" flag
expected_BUILD=$(cat $TOP/build/bazel/rules/aidl/golden_tests/BUILD.expected)
generated_BUILD=$(bazel query --config=bp2build //build/bazel/rules/aidl/golden_tests:all --output build | grep -v "^#")

if [ "$generated_BUILD" != "$expected_BUILD" ]
then
    echo "If the generated BUILD below is expected, update the snapshot in BUILD.expected with the new output"
    echo "$generated_BUILD"
    fail "generated BUILD output does not match with expected BUILD"
fi
