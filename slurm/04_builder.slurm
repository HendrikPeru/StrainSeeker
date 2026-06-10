#!/bin/bash
#SBATCH --job-name=04_builder
#SBATCH --partition=long
#SBATCH --cpus-per-task=96
#SBATCH --mem=900G
#SBATCH --time=30-00:00:00
#SBATCH --output=builder_%j.out
#SBATCH --error=builder_%j.err

#Exit on command errors and failed pipeline commands
set -eo pipefail

#Set variables
project_dir="${PROJECT_DIR}"
tree="${project_dir}/rapidnj/tree.nwk"
genomes="${project_dir}/genomes/ss_fna"
outdir="${project_dir}/ss_db"
builder="${project_dir}/strainseeker/builder.pl"
timing_file="${project_dir}/timings/builder.txt"
threads="${SLURM_CPUS_PER_TASK:-1}"
word_size=32

#Run from the StrainSeeker directory so additional methods are accessible
cd "${project_dir}/strainseeker"

start_time=$(date +%s)

#Build the database using the Newick tree and .fna genome directory
perl "${builder}" \
    -n "${tree}" \
    -d "${genomes}" \
    -o "${outdir}" \
    -t "${threads}" \
    -w "${word_size}"

end_time=$(date +%s)
runtime=$((end_time - start_time))

#Record timing and data from this step
{
    echo "Step: builder"
    echo "Started:  $(date -d @${start_time})"
    echo "Ended:    $(date -d @${end_time})"
    echo "runtime:  ${runtime} sec"
    echo "threads:  ${threads}"
    echo "Word:     ${word_size}"
} > "${timing_file}"
