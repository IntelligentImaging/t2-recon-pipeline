#!/bin/bash


show_help () {
cat << EOF
    USAGE: sh ${0##*/} [input dicom folder]
    Incorrect input supplied
EOF
}

if [[ $# -ne 1 || ! -d ${1} ]]; then
    show_help
    exit
fi 

input=$1
dicom=`dirname $input`
base=`basename $input`

apptainer exec \
-e --containall \
-B ${dicom}:/dicoms:ro \
-B bids_project/scaffold:/bids \
/lab-share/Neuro-Rollins-e2/Public/software/sifs/dcm2bids.sif dcm2bids_helper -o /bids -d /dicoms/${base}
