#!/bin/bash -ue
readonly n="${1:-1}"
readonly m="${2:-adbd}"
args=("$m")
for i in $(seq 1 "$n"); do
  args+=("$m-$i")
done
REPLICAS="$n" ./incremental_build.sh -c replicate -b staging --ci-mode "${args[@]}"

