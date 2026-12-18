#!/bin/bash


show_help () {
cat << EOF
    USAGE: sh ${0##*/} [-o||--overwrite] [-v||--validate] [--verbose] -- [input CRL dicom folder]
    Incorrect input supplied
EOF
}


die() {
    printf '%s\n' "$1" >&2
    exit 1
}
while :; do
    case $1 in
        -h|-\?|--help)
            show_help # help message
            exit
            ;;
        -o|--over)
            overwrite="--force_dcm2bids"
            ;;
        -v|--validate)
            validate="--bids_validate"
            ;;
        --verbose)
            verbose="--verbose"
            ;;
        --) # end of optionals
            shift
            break
            ;;
        -)?*
            printf 'warning: unknown option (ignored: %s)\n' "$1" >&2
            ;;
        *) # default case, no optionals
            break
    esac
    shift
done


if [[ $# -ne 1 || ! -d ${1} ]]; then
    show_help
    exit
fi 

# for SUBJsSCAN naming
base=`basename $1`
subj=`echo ${base} | sed -e 's,s.,,g'`
scan=`echo ${base} | sed -e 's,.*s,s,g'`

apptainer run \
-e --containall \
-B ${1}:/dicoms:ro \
-B config.json:/config.json:ro \
-B BIDS/rawdata:/bids/rawdata \
/lab-share/Neuro-Rollins-e2/Public/software/sifs/dcm2bids.sif --auto_extract_entities $validate $verbose \
-o /bids/rawdata -d /dicoms -c /config.json -p ${subj} -s ${scan} \
$overwrite

