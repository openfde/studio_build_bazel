#!/bin/bash
#
# This script rsyncs generated bp2build BUILD files from out/soong/bp2build to
# the top level AOSP source tree.
#
# Write BUILD files in declared packages:  ./build/bazel/scripts/bp2build-sync.sh write
# Remove BUILD files in declared packages: ./build/bazel/scripts/bp2build-sync.sh remove

set -euo pipefail

# We're in <root>/build/bazel/scripts
AOSP_ROOT="$(dirname $0)/../../.."

function err() {
    >&2 echo "$@"
    exit 1
}

if ! command -v jq &> /dev/null; then
  err "Error: This script requires jq. Install it and ensure it is on your PATH."
fi
soong_variables="${AOSP_ROOT}/out/soong/soong.variables"

# Configure the list of packages in build/make/core/bp2build_config.mk
packages="$(jq --raw-output '.Bp2BuildConvertSubtree | @sh' "${soong_variables}" | tr -d \')"
packages+=" "
packages+="$(jq --raw-output '.Bp2BuildConvertOptInModules | @sh' "${soong_variables}" | tr -d \')"


function write_build_files() {
  for package in $packages; do
    echo "Syncing $(dirname "${package}")"
    rsync -av \
      --include="*/" \
      --include="BUILD" \
      --exclude="*" \
      "${AOSP_ROOT}/out/soong/bp2build/${package}" \
      "${AOSP_ROOT}/$(dirname "${package}")"
  done
}

function remove_build_files() {
  pushd $AOSP_ROOT > /dev/null
  echo "Removing BUILD files.."
  for package in ${packages[@]}; do
    find "$package" -type f -name "BUILD" -exec rm -vf {} \; \
      || echo "No BUILD files found under $package."
  done
  popd > /dev/null
}

function help() {
  cat <<EOF
bp2build-sync.sh: synchronize and delete generated BUILD files.
Usage:
  ./bp2build-sync.sh write -- copies generated BUILD files from out/soong/bp2build
                              to the source tree, for declared packages.
  ./bp2build-sync.sh remove -- remove BUILD files for declared packages and all subpackages.
EOF
}

function run() {
  action=$1; shift

  case $action in
    "write")
      write_build_files
      ;;
    "remove")
      remove_build_files
      ;;
    "help")
      help
      ;;
    *)
      echo "Unknown bp2build-sync action: $action"
      help
      exit 1
  esac

  echo "Done."
}

run $@
