#!/bin/bash
#SBATCH --job-name=02_mash
#SBATCH --partition=main
#SBATCH --cpus-per-task=32
#SBATCH --mem=128G
#SBATCH --time=2-00:00:00
#SBATCH --output=02_mash_%j.out
#SBATCH --error=02_mash_%j.err

#Exit on command errors and failed pipeline commands
set -eo pipefail

#Set variables
project_dir="${PROJECT_DIR}"
fna_dir="${project_dir}/genomes/ss_fna"
mash_out="${project_dir}/mash_triangle"
list_file="${mash_out}/genome_files_short.txt"
distance_file="${mash_out}/distances_raw.phylip"
timing_file="${project_dir}/timings/02_mash_short.txt"
kmer_size=21
sketch_size=5000
threads="${SLURM_CPUS_PER_TASK:-32}"

#Make nessencary directories
mkdir -p "${mash_out}" "$(dirname "${timing_file}")" "${project_dir}/logs"

start_time=$(date +%s)

#Sanity check before running Mash on all genomes
genome_count=$(find "${fna_dir}" -maxdepth 1 -type f -name '*.fna' | wc -l)

if [ "${genome_count}" -lt 100 ]; then
    echo "ERROR: only ${genome_count} genomes found in ${fna_dir}"
    exit 1
fi

cd "${fna_dir}"

#Build a sorted list of genome filenames for Mash
find . -maxdepth 1 -type f -name '*.fna' \
    | sed 's#^\./##' \
    | sort \
    > "${list_file}"

#Write Mash lower-triangular PHYLIP-like distances
mash triangle \
    -p "${threads}" \
    -k "${kmer_size}" \
    -s "${sketch_size}" \
    -l "${list_file}" \
    > "${distance_file}"

end_time=$(date +%s)
runtime=$((end_time - start_time))

#Record timing and data from this step
{
    echo "Step: 02_mash"
    echo "Started:     $(date -d @${start_time})"
    echo "Ended:       $(date -d @${end_time})"
    echo "runtime:     ${runtime} sec"
    echo "Genomes:     ${genome_count}"
    echo "K-mer size:  ${kmer_size}"
    echo "Sketch size: ${sketch_size}"
} > "${timing_file}"
