#!/bin/bash

set -euo pipefail

out_dir="$@"
if [[ "${out_dir}" == "" ]]; then
  out_dir=/tmp/apex-progress
fi
mkdir -p "${out_dir}"

AOSP_ROOT="$(dirname $0)/../../../.."

"${AOSP_ROOT}"/build/soong/soong_ui.bash --make-mode \
  TARGET_PRODUCT=aosp_arm \
  TARGET_BUILD_VARIANT=eng \
  queryview \
  json-module-graph


function get_soong_names_from_queryview() {
  names=$( echo "${1}" \
    | grep "name=\"soong_module_name\"" \
    | sed -e "s/.*value=\"//g" \
    | sed -e "s/\"\/>$//" \
    | sort -u )
  echo "${names[@]}"
}

out="${out_dir}"/deps.csv
rm -rf "${out}"
echo "category,name,dep" >> "${out}"

function write_deps () {
  category=$1
  shift
  queryview_names=( $@ )

  for item in "${queryview_names[@]}"; do
    output=$(bazel query --config=queryview "${item}" --output xml 2> /dev/null)
    apex_name=$(get_soong_names_from_queryview "${output}")

    deps_output=$(bazel query --config=queryview --output=xml "deps(${item})" --output xml )
    dep_names=( $( get_soong_names_from_queryview "${deps_output}" ) )

    for dep in "${dep_names[@]}"; do
      echo "${category}"",""${apex_name}"",""${dep}" >> "${out}"
    done
  done
}

# Only apexes/apps that specify updatable=1 are mainline modules, the other are
# "just" apexes/apps. Often this is not specified in the process of becoming a
# mainline module as enables a number of validations.
# Ignore defaults and test rules.
QUERYVIEW_APEX_NAMES=( $( bazel query --config=queryview "attr(updatable, 1, //...) - kind(\"_defaults rule\", //...) - kind(\"apex_test_ rule\", //...)" ) )

write_deps apex "${QUERYVIEW_APEX_NAMES[@]}"

QUERYVIEW_VNDK_NAMES=$( bazel query --config=queryview "kind(\"apex_vndk rule\", //...)")
write_deps vndk "${QUERYVIEW_APEX_NAMES[@]}"

QUERYVIEW_SDK_REPO_HOST_NAMES=$( bazel query --config=queryview "kind(\"android_sdk_repo_host rule\", //...)")
write_deps host_sdk "${QUERYVIEW_SDK_REPO_HOST_NAMES[@]}"
