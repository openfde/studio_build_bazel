#! /bin/bash -u

# Compare object files used to build given executable between
# reference (i.e., Soong) and mixed builds.
# This script assumes that the executables are built as usual and
# then the directory with build results is renamed:
#   $ m com.android.adbd && mv out out.ref
#   $ m --bazel-mode-staging com.android.adbd && mv out out.mix
# Now we can run this script to compare `adbd` binaries between
# two builds as follows:
#   $ compare_elf.sh adbd out.ref out.mix
#

function die() { format=$1; shift; printf "$format\n" $@; exit 1; }
(($# == 3)) || die "usage: ${0##*/} ELF REFDIR OURDIR"
declare -r elf=$1 refdir=$2 ourdir=$3
[[ -d $refdir ]] || die "$refdir is not a build directory"
[[ -d $ourdir ]] || die "$outdir is not a build directory"

declare -r elf_input_files="${0%/*}"/elf_input_files.sh

# Build an associative array $ref_objects that maps an object file to its path
# Ignore prebuilts and .so files
function objects_map() {
    local -r name=$1 out_dir=$2 prefix="${3:-}"
    grep -v -e '^prebuilts/' -e '\.so$' | sed -nr \
     -e "1ideclare -A $name=(" \
     -e "s|^|$prefix|" \
     -e "s|^out/|$out_dir/|" \
     -e '/_bp2build_cc_library_static\.a/s|(.*)/(lib)?(lib[^/]*)(_bp2build_cc_library_static\.a)\((.+)\)$|["\3.a(\5)"]="\1/\2\3\4(\5)"|p' \
     -e '/_bp2build_cc_library_static\.a/!s|(.*)/(lib)?(lib[^/]*)\((.+)\)$|["\3(\4)"]="\1/\2\3(\4)"|p' \
     -e 's|(.*)/([^/]*\.s?o)$|["\2"]="\1/\2"|p' \
     -e '$i)'
}

reffiles=$(mktemp --suffix=.ref)
"$elf_input_files" $elf $refdir >$reffiles || exit 1
. <(objects_map ref_objects $refdir <$reffiles )

ourfiles=$(mktemp --suffix=.our)
mix_path=$elf
[[ $mix_path =~ .so$ ]] || mix_path=$elf.unstripped
"$elf_input_files" $mix_path $ourdir >$ourfiles || exit 1
declare -r bazel_prefix=out/bazel/output/execroot/__main__/
. <(objects_map our_objects $ourdir $bazel_prefix <$ourfiles )

# well-known key equivalences
declare -Ar equivalences=(
    ["libadbd__internal_root.lo(main.o)"]="main.o"
    ["libadbd__internal_root.lo(libbuildversion.o)"]="libbuildversion.a(libbuildversion.o)"
    ["crtend.o"]="crtend_android.o")

for k in "${!equivalences[@]}"; do
    if [[ -v "our_objects[$k]" ]]; then
        our_objects["${equivalences[$k]}"]="${our_objects[$k]}"
        unset "our_objects[$k]"
    fi
done

declare -a missing extra common
function classify() {
  comm <(printf "%s\n" "${!ref_objects[@]}" | sort) <(printf "%s\n" "${!our_objects[@]}" | sort) \
    | sed -nr '/^\t\t/{s|^\t\t(.*)|common+=("\1")|p;d};/^\t/{s|^\t(.*)|extra+=("\1")|p;d};s|(.*)|missing+=("\1")|p'
}

. <(classify)

if [[ -v missing ]]; then
    printf "The following input object files are missing:\n"
    for o in "${missing[@]}"; do
        printf "  %s\n" "${ref_objects[$o]}"
    done
fi

if [[ -v extra ]]; then
    printf "The following input object files are extra:\n"
    for o in "${extra[@]}"; do
        printf "  %s\n" "${our_objects[$o]}"
    done
fi

comparator=$(mktemp /tmp/elfdiff.XXXXXX)
GOWORK=$PWD/build/bazel/mkcompare/go.work go build -o $comparator android/bazel/mkcompare/elfdiff/... || exit 1

for o in "${common[@]}"; do echo "${ref_objects[$o]} ${our_objects[$o]}"; done |\
  parallel --colsep ' ' $comparator {1} {2}
