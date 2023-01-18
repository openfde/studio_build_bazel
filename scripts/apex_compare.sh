#! /bin/bash -eu

# Compares two APEX files.
# This script is aimed at regression testing. It allows to compare an
# APEX target built by Bazel to the same target built by Soong.
# In the code below we call the target built by Soong the reference APEX,
# and the one build by Bazel 'our' APEX.
#
# An APEX is a ZIP archive, so we treat each APEX as a file system and
# compare these two file systems. The script displays:
#  - missing files (those in the reference APEX missing from our APEX)
#  - extra files (those only in our APEX)
#  - for each file present in both, their difference.
# The main part of an APEX is an image file (payload.img), which is an
# image of a filesystem in EXT2 format. The script "mounts" such image
# and then compares them side by side.
#
# This script relies on the presence of an executable (binary/script)
# to "mount" a file of certain formats as file systems. It runs this
# executable as follows:
# * mount ZIPFILE at DIR:
#    view_file_as_fs zip ZIPFILE DIR
# * unmount ZIPFILE at DIR:
#    view_file_as_fs -u zip DIR
# * mount EXT2 image IMGFILE at DIR:
#    view_file_as_fs ext2 IMGFILE DIR
# * unmount EXT2 image IMGFILE at DIR:
#    view_file_as_fs -u ext2 DIR
# If you have fuse-ext2 and fuse-zip FUSE file systems installed,
# you can use the script below as such executable. Otherwise, "mounting"
# Zip file may be unzipping it, and "mounting" EXT2 file system can be
# achieved with the help of `deapexer` application.
#
# There are two ways to specify the APEX files to be compared:
# 1. Explicitly:
#       apex_compare.sh REF_APEX OUR_APEX
# 2. Compare APEX targets from two builds, reference and ours:
#       apex_compare.sh TARGET REF_DIR OUR_DIR
#    The script will compare REF_DIR/**/system/apex/TARGET.apex
#    and OUR_DIR/**/system/apex/TARGET.apex and compare them.
#    The comparison will be more detailed as this way the script
#    will be able to provide detailed difference between ELF files
#    inside APEX.

function die() { format=$1; shift; printf "$format\n" $@; exit 1; }

function find_apex() {
    local -ar f=($(find $2 -path "*/system/apex/$1.apex"))
    ((${#f[*]}==1)) || die "$2 should contain a single APEX with path ending with system/apex/$1.apex"
    echo ${f[0]}
}

# The script to locate original ELF file for an ELF file in APEX:
declare -r apex_elf_origins="${0%/*}"/apex_elf_origins.sh
declare -r elf_compare_builds="${0%/*}"/elf_compare.sh

# Delouse
case $# in
    2)
        declare -r ref_apex=$1 our_apex=$2 ref_dir='' our_dir='' target=''
        for f in $ref_apex $our_apex; do
            [[ -f $f ]] || die "$f does not exist"
        done
        ;;
    3) declare -r target=$1 ref_dir=$2 our_dir=$3
        for f in $ref_dir $our_dir; do
            [[ -d $f ]] || die "$f does not exist"
        done
        declare -r ref_apex=$(find_apex $target $ref_dir)
        declare -r our_apex=$(find_apex $target $our_dir)
        [[ -n "$ref_apex" && -n "$our_apex" ]] || exit 1
        # ref_elf_map maps ELF paths in reference APEX to their source paths:
        . <(echo "declare -A ref_elf_map=("; $apex_elf_origins $target $ref_dir; echo ")")
        # our_elf_map does the same for our APEX:
        . <(echo "declare -A our_elf_map=("; $apex_elf_origins $target $our_dir; echo ")")
        ;;
    *) die "usage:\n  ${0##*/} REF_APEX OUR_APEX\nor\n  ${0##*/} TARGET REF_DIR OUR_DIR" ;;
esac

# Maybe we are lucky.
cmp -s $ref_apex $our_apex && exit

declare -r file_as_fs_viewer=$(which view_file_as_fs)
if [[ -z "${file_as_fs_viewer}" ]]; then
    cat <<"EOF"
You need to have file-as-filesystem viewer application `view_file_as_fs`
on the PATH. If you have FUSE's fuse-ext2 and fuse-zip installed, you
can use the following script as `view_file_as_fs`:

#!/bin/bash -eu
#
# Mounts a file as a read-only filesystem or unmounts such previously
# mounted file system.
# This script can mount a zip file or an file containing an ext2 image
# as a file system. It requires the presence of fuse-zip and fuse-ext2
# FUSE packages.
function die() { format=$1; shift; printf "$format\n" $@; exit 1; }
function usage() {
    die "Usage:\n ${0##*/} {ext2|zip} FILE MOUNT-POINT\nor\n ${0##*/} -u {ext2|zip} MOUNT-POINT"
}

declare umount=
while getopts "u" opt; do
    case $opt in
      u) umount=t ;;
      ?) usage
    esac
done

shift $(($OPTIND-1))
if [[ -n "$umount" ]]; then
    (($#==2)) || usage
    mount | grep -q "on $2 " && umount "$2"
else
    (($#==3)) || usage
    declare -r file="$2" mt="$3"
    [[ -d "$mt" && -z "$(ls -1A $mt)" ]] || die "$mt should be an empty directory"
    case "$1" in
        ext2) fuse-ext2 "$file" "$mt" ;;
        zip)
            [[ -f $file ]] || die "$file is not a file"  # Because fuse-zip silently mounts it as empty
            fuse-zip "$file" "$mt" ;;
        *) usage ;;
    esac
fi
EOF
    exit 1
fi

# "Mounts" file as filesystem and prints the sorted list of files in it.
function mount_and_list() {
    $file_as_fs_viewer $1 $2 $3 2>/dev/null
    find $3 -type f -printf "%P\n"
}

function cleanup() {
    for d in $fuse_dir/*.img; do
        $file_as_fs_viewer -u ext2 $d || /bin/true
    done
    for d in $fuse_dir/*.apex; do
        $file_as_fs_viewer -u zip $d || /bin/true
    done
    rm -rf $fuse_dir
}

function print_header() {
    printf "$sep"
    sep="=========================\n"
    echo "$@"
}

function dump_proto() {
    protoc --decode $1 $2
}

function dump_buildinfo() {
    dump_proto apex.proto.ApexBuildInfo system/apex/proto/apex_build_info.proto
}

function dump_apex_manifest() {
    dump_proto apex.proto.ApexManifest system/apex/proto/apex_manifest.proto
}

function compare_elf_image() {
    local -r elf=$1
    [[ -v ref_elf_map[$elf] ]] || die "Cannot find the origin of $elf in $ref_apex"
    [[ -v our_elf_map[$elf] ]] || die "cannot find the origin of $elf in $our_apex"
    local -r ref_linked="${ref_elf_map[$elf]}" our_linked="${our_elf_map[$elf]}"
    $elf_compare_builds $ref_dir $ref_linked $our_dir $our_linked || sed -i "1i${ref_linked}\n>${our_linked}" -e 's/^/    /' || /bin/true
}

function compare_generic() {
    # TODO: should do more than just size comparison.
    sizes=($(stat --format "%s" $fuse_dir/{ref,our}.img/$1))
    delta=$((${sizes[1]}-${sizes[0]}))
    (($delta==0)) || printf "      size differs: %d (%d)\n" ${sizes[1]} $delta
}

function compare_images() {
    local -r ref_img=$1 our_img=$2

    # Mount each APEX and save its sorted contents. Classify the contents
    mount_and_list ext2 $ref_img $fuse_dir/ref.img >$fuse_dir/ref.img.list
    mount_and_list ext2 $our_img $fuse_dir/our.img >$fuse_dir/our.img.list
    . <(classify $fuse_dir/ref.img.list $fuse_dir/our.img.list; /bin/true)

    # Now we have missing/extra/common holding respective file lists. Compare
    ((${#missing[@]}==0)) || \
      { printf "Missing image files:"; printf " %s" ${missing[@]}; printf "\n"; }
    ((${#extra[@]}==0)) || \
      { printf "Extra image files:"; printf " %s" ${extra[@]}; printf "\n"; }
    [[ -n "$ref_dir" ]] || \
      printf "note: if you want to show detailed ELF difference, run this script as\n"\
"${0##*/} TARGET REF_DIR OUR_DIR\n"
    for f in "${common[@]}"; do
        cmp -s $fuse_dir/{ref,our}.img/$f && continue
        print_header "$f in image differs"
        case $f in
            etc/init.rc)
                diff $fuse_dir/{ref,our}.img/$f || /bin/true
                ;;
            apex_manifest.pb)
                diff <(dump_apex_manifest <$fuse_dir/ref.img/$f) <(dump_apex_manifest <$fuse_dir/our.img/$f) || bin/true
                ;;
            bin/*|lib/*|lib64/*)
                if [[ -n "$ref_dir" ]]; then
                    compare_elf_image $f | sed -e 's/^/    /'
                else
                    compare_generic $f
                fi
                ;;
            *)
                compare_generic $f
                ;;
        esac
    done
}

# Prints the script that sets `missing`/`extra`/`common` shell
# variable to an array containing corresponding files, i.e. its
# output is
#   declare declare -a missing=() extra=() common=()
#   missing+=(missing_file)
#   extra+=(extra_file)
#   common+=(common_file)
#   .....
function classify() {
    comm $1 $2 | sed -nr \
      -e '1ideclare -a missing=() extra=() common=()' \
      -e '/^\t\t/{s/\t\t(.*)/common+=(\1)/p;d}' \
      -e '/^\t/{s/^\t(.*)/extra+=(\1)/p;d}' \
      -e 's/(.*)/missing+=(\1)/p'; /bin/true
}

fuse_dir=$(mktemp -d --tmpdir apexfuse.XXXXX)
mkdir -p $fuse_dir/{our,ref}.{apex,img}
trap cleanup EXIT
sep=""

# Mount each APEX and save its sorted contents. Classify the contents
mount_and_list zip $ref_apex $fuse_dir/ref.apex >$fuse_dir/ref.apex.list
mount_and_list zip $our_apex $fuse_dir/our.apex >$fuse_dir/our.apex.list
. <(classify $fuse_dir/ref.apex.list $fuse_dir/our.apex.list; /bin/true)

# Now we have missing/extra/common holding respective file lists. Compare
((${#missing[@]}==0)) || { printf "Missing files:"; printf " %s" ${missing[@]}; printf "\n"; }
((${#extra[@]}==0)) || { printf "Extra files:"; printf " %s" ${extra[@]}; printf "\n"; }


for f in "${common[@]}"; do
    cmp -s $fuse_dir/{ref,our}.apex/$f && continue
    # File differs, compare known file types intelligently
    case $f in
        AndroidManifest.xml)
            print_header $f differs:
            diff \
              <(aapt dump xmltree $fuse_dir/ref.apex AndroidManifest.xml) \
              <(aapt dump xmltree $fuse_dir/our.apex AndroidManifest.xml) || /bin/true
            ;;
        apex_build_info.pb)
            print_header $f differs:
            diff <(dump_buildinfo <$fuse_dir/ref.apex/$f) <(dump_buildinfo <$fuse_dir/our.apex/$f) || /bin/true
            ;;
        manifest.pb)
            print_header $f differs:
            diff <(dump_apex_manifest <$fuse_dir/ref.apex/$f) <(dump_apex_manifest <$fuse_dir/our.apex/$f) || bin/true
            ;;
        apex_payload.img)
            print_header image $f differs, mounting it:
            compare_images $fuse_dir/{ref,our}.apex/$f
            ;;
        META-INF/*)
            # Ignore these. They are derived from the rest
            # showing their difference does not help.
            ;;
        *)
            print_header $f
            diff $fuse_dir/{ref,our}.apex/$f || /bin/true
            ;;
    esac
done
