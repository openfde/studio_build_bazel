#!/bin/bash
# This script builds two Bazel classes which output the default checks in
# the Errorprone versions in Soong and Bazel.
# It then runs a python script that generates a file of flags that can be
# applied to Bazel that will ensure Bazel has the same default bugprone patterns
# as Soong's version of Errorprone.
#
#
# Usage: errorproneDiffFlags.sh  <path to repository root>


BASEDIR=$1
TEMP_SOONG_DIR=$(mktemp -d)
TEMP_BAZEL_DIR=$(mktemp -d)
SOONGFILE=$(mktemp)
BAZELFILE=$(mktemp)

b build //build/bazel/rules/java/errorprone:PrintSoongClasses
"${BASEDIR}/bazel-bin/build/bazel/rules/java/errorprone/PrintSoongClasses" > $SOONGFILE

b build //build/bazel/rules/java/errorprone:PrintBazelClasses
"${BASEDIR}/bazel-bin/build/bazel/rules/java/errorprone/PrintBazelClasses" > $BAZELFILE

python "${BASEDIR}/build/bazel/rules/java/errorprone/getErrorProneDefaultDiffs.py" --soong_file=$SOONGFILE --bazel_file=$BAZELFILE


