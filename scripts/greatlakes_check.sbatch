#!/bin/bash
# Checks the install on a GPU node. From the GLEAN folder:
#   sbatch --account=YOUR_ACCOUNT --partition=spgpu scripts/greatlakes_check.sbatch
# Then read glean_check.log. Your accounts and partitions are in the output of check_greatlakes.sh.
#SBATCH --job-name=glean_check
#SBATCH --nodes=1
#SBATCH --cpus-per-task=4
#SBATCH --mem=24g
#SBATCH --gres=gpu:1
#SBATCH --time=00:15:00
#SBATCH --output=glean_check.log

cd "$SLURM_SUBMIT_DIR"
nvidia-smi
bash scripts/check_install.sh
