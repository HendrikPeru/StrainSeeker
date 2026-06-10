#!/bin/bash

# Stop immediately if a command fails, if an undefined variable is used or if any command in a pipe fails.
set -euo pipefail

#Set variables
project_dir="${PROJECT_DIR}"
slurm_dir="${project_dir}/slurm"
log_dir="${project_dir}/logs"

#Make log directory for the Slurm jobs
mkdir -p "${log_dir}"

#Submit the all the Slurm jobs in pipeline order, each job after the first starts only if the previous job has finished successfully
job_id1=$(sbatch --parsable "${slurm_dir}/01_download.slurm")
job_id2=$(sbatch --parsable --export=ALL --dependency=afterok:${job_id1} "${slurm_dir}/02_mash_triangle.slurm")
job_id3=$(sbatch --parsable --export=ALL --dependency=afterok:${job_id2} "${slurm_dir}/03_1_converter.slurm")
job_id4=$(sbatch --parsable --export=ALL --dependency=afterok:${job_id3} "${slurm_dir}/03_2_rapidnj.slurm")
job_id5=$(sbatch --parsable --export=ALL --dependency=afterok:${job_id4} "${slurm_dir}/04_builder.slurm")

#Submitted job IDs
echo "Submitted jobs:"
echo "01_download:       ${job_id1}"
echo "02_mash_triangle:  ${job_id2}"
echo "03_1_converter:    ${job_id3}"
echo "03_2_rapidnj:      ${job_id4}"
echo "04_builder:        ${job_id5}"
