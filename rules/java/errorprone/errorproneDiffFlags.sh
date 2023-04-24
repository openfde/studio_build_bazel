#!/bin/bash
# This script extracts the contents of the jar files with ErrorProne  and then
# disassembles it.
# It then runs a python script that interprets the disassembled content and
# generates a file of flags that can be applied to Bazel that will ensure
# Bazel has the same default bugprone patterns as Soong's version of Errorprone.
# usage source errorproneDiffFlags.sh pathToRootDir
#
# Usage: errorproneDifffalgs.sh  <path to repository root>


BASEDIR=$1
TEMP_SOONG_DIR=$(mktemp -d)
TEMP_BAZEL_DIR=$(mktemp -d)
SOONGFILE=$(mktemp)
BAZELFILE=$(mktemp)
CLASSNAME="com/google/errorprone/scanner/BuiltInCheckerSuppliers.class"
SOONGJAR="/external/error_prone/error_prone/error_prone_core-2.15.0-with-dependencies.jar"
BAZELJAR="/prebuilts/bazel/common/remote_java_tools/java_tools/JavaBuilder_deploy.jar"

unzip "${BASEDIR}/${SOONGJAR}" $CLASSNAME -d $TEMP_SOONG_DIR
javap -c "${TEMP_SOONG_DIR}/${CLASSNAME}" > $SOONGFILE

unzip "${BASEDIR}/${BAZELJAR}" $CLASSNAME -d $TEMP_BAZEL_DIR
javap -c "${TEMP_BAZEL_DIR}/${CLASSNAME}" > $BAZELFILE

python "${BASEDIR}/build/bazel/rules/java/errorprone/getErrorProneDefaultDiffs.py" --soong_file=$SOONGFILE --bazel_file=$BAZELFILE


