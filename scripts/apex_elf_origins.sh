#!/bin/bash -eu

# For each ELF file in the given APEX locate the original ELF built by linker
# in the given build tree. Print
#   <ELF in APEX> <original ELF path>
# pairs.
#
function die() { format=$1; shift; printf >&2 "$format\n" $@; exit 1; }

# As sed does not provide \Q..\E metacharacters, quote each character.
function escape() {
    sed 's/[^^]/[&]/g; s/\^/\\^/g'
}

# Print the path to the unstripped ELF file for the given ELF.
function locate_unstripped() {
    # Regardless of the build flavor (soong/mixed), the stripped
    # ELF is built by running  strip.sh ... -i <unstripped> -o <stripped>
    #set -x
    escaped_path=$(escape <<<"$1")
    sed -nr -e "s|.*strip\.sh.*-i ([^ ]+) -o ${escaped_path}.*|\1|p" $logs
}

function locate_unhashed() {
    escaped_path=$(escape <<<"$1")
    sed -nr -e "s|.*/bssl_inject_hash -in-object ([^ ]+) -o ${escaped_path}.*|\1|p" $logs
}

function is_linker_output() {
    escaped=$(escape <<<"$1")
    zgrep -q -e "bin/clang\+\+.* -o [^ ]*$escaped " $logs
}


function maybe_unhash() {
    local path=$1
    if ! is_linker_output $path; then
        path=$(locate_unhashed $path)
        [[ -n "$path" ]] || return
        is_linker_output $path || return
    fi
    echo $path
}

function locate_mixed1() {
    # In the mixed build the sequence of steps from the original ELF to
    # the one packed into APEX is as follows:
    #    [bssl_inject_hash --in-object ... -o orig ]
    #    ln -sf orig versioned
    #    strip versioned temp
    #    cp -f temp final
    # we backtrack this sequence
    if [[ $1 =~ .so ]]; then
        path=$(escape <<<"$1")
        path=$(sed -nr "s|.*cp -f ([^ ]*) *$path.*|\1|p" $logs)
        [[ -n "$path" ]] || return
    else
        path=$1
    fi
    path=$(locate_unstripped $path)
    [[ -n "$path" ]] || return

    if [[ -L $remappedtop/$path ]]; then
        path=$(readlink $remappedtop/$path)
        path=${path#*$bazeltop/}
    fi
    maybe_unhash $path
}

function locate_mixed() {
    # $mappings_file maps files' path in APEX to its origin in the
    # source tree. The file is in JSON format.
    # Find mapping file path. We assume the build used out/ as output
    # directory, and that the `apexer` invocation that refers to it runs
    # with current directory being $bazeltop
    bazeltop=out/bazel/output/execroot/__main__
    remappedtop=${bazeltop/out/$dir}
    mappings_file=$remappedtop/$mappings_file

    # Output a script that sets $mappings associative array that maps
    # each ELF file's name in APEX to its path in the build tree.
    # We assume that ELF files reside on bin/ and lib*/directories
    # in the APEX. We then source this file.
    . <(sed 's|[{}"]||g;s|:| |g;s|,|\n|g' $mappings_file | sed -nr -e '1ideclare -A mappings=(' -e '/^bin|lib/p;$a\)')

    for x in ${!mappings[@]}; do
        original_elf=$(locate_mixed1 "${mappings[$x]}")
        if [[ -n "$original_elf" ]]; then
            printf "%s %s\n" $x $original_elf
        else
            printf "warning: cannot find how $x in $dir was built\n" >&2
        fi
    done
}

function locate_soong1() {
    local elf=$(locate_unstripped $1)
    [[ -n $elf ]] || return
    maybe_unhash $elf
}

function locate_soong() {
    # Soong build copie the files to be included into APEX using generated
    # APEX.apex.unsigned.copy_commands script and then copying it. Backtrack the steps:
    interapex=$(sed -nr "s|.*cp -f -d ([^ ]*/${apex}\.apex) [^ ]*${apex}\.apex.*|\1|p" $logs)
    [[ -n $interapex ]] || { printf "cannot locate $apex\n"; exit 1; }
    # The copy_commands script contains
    #   mkdir ... && cp -f from1 to1 && cp -f from2 to2 && ...
    # Look for `cp -f` commands for the destinations of interest.
    . <(sed -e 's| *&& *|\n|g' ${interapex/out/$dir}.unsigned.copy_commands | \
      sed -nr -e '1ideclare -A mappings=(' -e "s:cp -f ([^ ]+) ${interapex/$apex.apex/image.apex/}((bin|lib)[^ ]+).*:\2 \1:p" -e '$a)\')
    for x in ${!mappings[@]}; do
        original_elf=$(locate_soong1 "${mappings[$x]}")
        if [[ -n "$original_elf" ]]; then
            printf "%s %s\n" $x $original_elf
        else
            printf "warning: cannot find how $x in $dir was built\n" >&2
        fi
    done
}

(($#==2)) || die "${0##*/} APEX-TARGET DIR"
declare -r apex=$1 dir=$2
logs=$(mktemp)
zcat $dir/verbose.log.gz >$logs
trap " rm $logs" EXIT

# Mixed build command to run the apexer references the mapping file
# APEXapex_file_mapping.json.
mappings_file=$(sed -nr "s|.*(bazel-out/[^ ]*/${apex}_apex_file_mapping.json) .*|\1|p" $logs)
if [[ -n "$mappings_file" ]]; then
    locate_mixed
else
    locate_soong
fi


