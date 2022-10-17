#!/bin/bash -eu

# Touch the output file (first argument) if any of the input files is newer than
# it. Used to only re-run mixed-mode analysis when a Bazel-related file changed
# in the input tree. For a further explanation on how this works, see
# pruneWorkspaceForAnalysisInvocation in build/soong/ui/build/soong.go .

OUTPUT="$1"
shift

if [[ ! -e "$OUTPUT" ]]; then
  # Outputr file does not exist, create it
  touch "$OUTPUT"
  exit 0
fi

for i in "$@"; do
  if [[ "$i" -nt "$OUTPUT" ]]; then
    # An input file that actually matters was changed.
    touch "$OUTPUT"
    exit 0
  fi
done

# No significant inputs changed. Do not touch the output. The corresponding
# Ninja rule has restat = true set, which means that no further rebuilding
# will be done.
exit 0

