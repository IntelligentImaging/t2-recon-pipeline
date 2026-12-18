#!/bin/bash
 
#SBATCH --partition=bch-gpu                                # queue to be used
#SBATCH --time=2:00:00                         # Running time (in hours-minutes-seconds)
#SBATCH --job-name=nesvor                      # Job name
#SBATCH --mail-type=BEGIN,END,FAIL              # send and email when the job begins, ends or fails
#SBATCH --mail-user=clemente.velasco-annis@childrens.harvard.edu          # Email address to send the job status
#SBATCH --output=slurmlogs/output_%j.txt                  # Name of the output file
#SBATCH --nodes=1                              # Number of compute nodes
#SBATCH --ntasks=16                             # Number of cpu cores on one node
#SBATCH --gpus=1
#SBATCH --mem=32G


show_help () {
cat << EOF
    USAGE: sh ${0##*/} [input nesvor folder]
    Incorrect input supplied
EOF
}

if [ $# -ne 1 ]; then
    show_help
    exit
fi 

bash ~/t2-recon-pipeline/nesvor.sh -d -s -i 8000 -b -p sub $1
