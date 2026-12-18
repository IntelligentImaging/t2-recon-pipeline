#!/bin/bash
 
#SBATCH --partition=bch-gpu                                # queue to be used
#SBATCH --time=24:00:00                         # Running time (in hours-minutes-seconds)
#SBATCH --job-name=multibounti                      # Job name
#SBATCH --mail-type=BEGIN,END,FAIL              # send and email when the job begins, ends or fails
#SBATCH --mail-user=clemente.velasco-annis@childrens.harvard.edu          # Email address to send the job status
#SBATCH --output=slurmlogs/output_%j.txt                  # Name of the output file
#SBATCH --nodes=1                              # Number of compute nodes
#SBATCH --ntasks=4                             # Number of cpu cores on one node
#SBATCH --gres=gpu:1
#SBATCH --mem=24G

sh ~/t2-recon-pipeline/bounti.sh -m $1
