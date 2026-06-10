#!/bin/bash
#SBATCH --job-name=03_2_rapidnj
#SBATCH --partition=main
#SBATCH --cpus-per-task=8
#SBATCH --mem=900G
#SBATCH --time=4-00:00:00
#SBATCH --output=03_2_rapidnj_%j.out
#SBATCH --error=03_2_rapidnj_%j.err

#Exit on command errors and failed pipeline commands
set -eo pipefail

#Set variables
project_dir="${PROJECT_DIR}"
distance_file="${project_dir}/mash_triangle/distances_full.phylip"
rapidnj_out="${project_dir}/rapidnj"
tree_raw="${rapidnj_out}/tree_raw.nwk"
tree_file="${rapidnj_out}/tree.nwk"
timing_file="${project_dir}/timings/03_2_rapidnj.txt"

#Make nessencary directories
mkdir -p "${rapidnj_out}" "$(dirname "${timing_file}")"

threads="${SLURM_CPUS_PER_TASK:-8}"

start_time=$(date +%s)

#Stop if the converter did not create the full matrix
if [ ! -f "${distance_file}" ]; then
    echo "ERROR: distance file not found: ${distance_file}"
    exit 1
fi

#Build phylogenetic tree
rapidnj \
    "${distance_file}" \
    -i pd \
    -o t \
    -c "${threads}" \
    -n \
    > "${tree_raw}"

#Normalize names for StrainSeeker builder: remove quotes and .fna suffixes from leaves
sed "s/'//g; s/\.fna//g" "${tree_raw}" > "${tree_file}"

end_time=$(date +%s)
runtime=$((end_time - start_time))

#Count expected GCF leaves in the generated Newick tree
leaf_count=$(grep -o "GCF_[0-9]*\.[0-9]*" "${tree_file}" | wc -l)

#Record timing and data from this step
{
    echo "Step: 03_rapidnj"
    echo "Started:  $(date -d @${start_time})"
    echo "Ended:    $(date -d @${end_time})"
    echo "runtime:  ${runtime} sec"
    echo "Leaves:   ${leaf_count}"
} > "${timing_file}"
