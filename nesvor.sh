#!/bin/bash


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
        -p|--prefix)
            if [[ -n "$2" ]] ; then
                PREF="$2" # Specify prefix for input images
                shift
            else die 'error: no prefix supplied'
            fi
            ;;
        -b|--bids)
            BIDS=1 # assume bids folder structure
            ;;
        -i|--iter)
            if [[ -n $2 ]] ; then
                ITER=$2 # specify training iterations
                shift
            else die 'error: provide number of training iterations'
            fi
            ;;
        -r|--resolution)
            if [[ -n "$2" ]] ; then
                RESO=$2 # Specify resolution
                shift
            else
                die 'error: no resolution supplied'
            fi
            ;;
        -s|--smooth)
            SMOOTH="--image-regularization edge --weight-image 2.5 --delta 0.02"
            ;;
        -e|--bet)
            let FETALBET=1 # activate fetal-bet mode
            ;;
        -u|--usermasks)
            let USERMASK=1 # activate user mask mode
            ;;
        -d|--dilate)
            if [[ $2 -gt 0 ]] ; then
                DFAC=$2
                shift
                DILATE="--dilation-radius-seg $DFAC" # activate nesvor dilate mode
            else die 'error: specify dilation factor (15 seems to match SVRTK pipeline OK)'
            fi
            ;;
        -c|--command)
            if [[ -f $2 ]] ; then
                CMDSCRIPT=$2 # specify script for nesvor container command
                shift
            else
                die 'error: supply a command script to run in the container'
            fi
            ;;
        --) # end of optionals
            shift
            break
            ;;
        -)?*
            printf 'warning: unknown option (ignored: %s\m' "$1" >&2
            ;;
        *) # default case, no optionals
            break
    esac
    shift
done


show_help () {
cat << EOF
    USAGE: sh ${0##*/} [-p PREFIX] [-r 0.x] [-e|--bet] -- [input directory]
    Incorrect input supplied

    -p      Set input stack file prefix (default=fetus)
    -b      BIDS mode (assume folders are organized subj/ses/nesvor/)
    -r      Set output resolution (default=0.5)
    -i      Set number of training iterations (default=6000)
    -e      Fetal-BET (brain extraction tool) mode. Can use if NeSVoR stack --segmentation is failing.
            Runs Razieh Fetal-BET on all input masks, dilates result, crops stacks, and uses cropped stacks instead.
            Omits --segmentation argument from NeSVoR command. (Takes priority over User Mask mode).
    -u      User mask mode. Assumes directory already has mask_fetus_x.nii.gz files in the folder.
    -s	    Smooth mode: Edge regularization (which is default), weight-image and delta adjusted
    -d      Dilate mask (--dilation-radius-seg 5), overwrites FETAL-BET mode
    -c SCRIPT   Command mode (input a script to run in container for recon command)
EOF
}

if [ $# -ne 1 ]; then
    show_help
    exit
fi

if [[ ! -n $PREF ]] ; then
    PREF="fetus"
fi

if [[ ! -n $RESO ]] ; then
    RESO="0.5"
fi

if [[ ! -n $ITER ]] ; then
    ITER="6000"
fi

indir=`readlink -f $1`
if [[ ! -d $indir ]] ; then die "input dir doesnt exist" ; fi


sesdir=`dirname $indir`
ses=`basename $sesdir`
if [[ $BIDS = 1 ]] ; then
    subjdir=`dirname $sesdir`
    subj=`basename $subjdir`
    id="${subj}_${ses}"
else
    id="${ses}"    
fi


output=${indir}/nesvor_${id}.nii.gz
output_dil=${indir}/DILnesvor_${id}.nii.gz

echo Reconstruction: $indir

if [[ -f $CMDSCRIPT ]] ; then
    echo Command script mode
    singularity exec --nv docker://junshenxu/nesvor bash `echo $CMDSCRIPT`
    exit
fi

cmd="nesvor reconstruct --output-volume ${output} --bias-field-correction --output-resolution ${RESO} --n-iter ${ITER} ${SMOOTH}"
if [[ -n $DILATE ]] ; then
    cmd_dil="nesvor reconstruct --output-volume ${output_dil} --bias-field-correction --output-resolution ${RESO} --n-iter ${ITER} ${SMOOTH} ${DILATE}"
fi


#if [[ -f $output ]] ; then
#    echo $output already exists

if [[  $FETALBET = 1 || $USERMASK = 1 ]] ; then
    if [[ $FETALBET = 1 && $DILATE = 1 ]] ; then # if dilation is set, we dilate the fetal-bet masks
        echo FETAL-BET mode
        echo Masking stacks
        sh ${FETALSH}/fetal-bet.sh -d 9 -p ${PREF} ${indir}
    elif [[ $FETALBET = 1 ]] ; then 
        echo FETAL-BET mode
        echo Masking stacks
        sh ${FETALSH}/fetal-bet.sh -p ${PREF} ${indir}
    else
        echo Will try to use already-existing stack masks
    fi
    
    cmd="${cmd} --stack-masks ${indir}/mask_${PREF}*z"
    cmd_dil="${cmd_dil} --stack-masks ${indir}/mask_${PREF}*z"

fi

if [[ -n $DILATE ]] ; then

    echo Running NeSVoR reconstruction - dilated recon
    echo "${cmd_dil} --input-stacks ${indir}/${PREF}*z" > ${indir}/cmd_dil_nesvor.sh
    singularity exec --nv docker://junshenxu/nesvor ${cmd_dil} --input-stacks ${indir}/${PREF}*z --segmentation
    echo recon done!

elif [[ -n $FETALBET ]] ; then
    echo Running NeSVoR reconstruction - dilated recon
    echo "${cmd_dil} --input-stacks ${indir}/${PREF}*z" > ${indir}/cmd_dil_nesvor.sh
    singularity exec --nv docker://junshenxu/nesvor ${cmd_dil} --input-stacks ${indir}/${PREF}*z 
    echo recon done!
else
    echo "Dilation mode / FETAL-BET mode not used"
fi

echo Bias correction - dilated recon
if [[ -f $output_dil ]] ; then
    echo "Additional n4 bias correction"
    singularity exec --nv docker://junshenxu/nesvor python3 ${FETALSH}/n4biascorrect.py -i ${output_dil} -o ${indir}/bDILnesvor_${id}.nii.gz
else
    echo "Output not found- not doing n4 bias correction"
fi

echo "Running NeSVoR segmentation and reconstruction (not dilated)"
#echo command is ${cmd} --input-stacks ${indir}/${PREF}*z --segmentation
echo "${cmd} --input-stacks ${indir}/${PREF}*z --segmentation" > ${indir}/cmd_nesvor.sh
singularity exec --nv docker://junshenxu/nesvor ${cmd} --input-stacks ${indir}/${PREF}*z --segmentation 
echo recon done!

echo "Bias correction (not dilated)"
if [[ -f $output ]] ; then
    echo "Additional n4 bias correction"
    singularity exec --nv docker://junshenxu/nesvor python3 ${FETALSH}/n4biascorrect.py -i ${output} -o ${indir}/bnesvor_${id}.nii.gz
else
    echo "Output not found- not doing n4 bias correction"
fi
