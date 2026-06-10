#!/bin/bash
#SBATCH --job-name=03_1_converter
#SBATCH --partition=main
#SBATCH --cpus-per-task=1
#SBATCH --mem=900G
#SBATCH --time=2-00:00:00
#SBATCH --output=03_1_converter_%j.out
#SBATCH --error=03_1_converter_%j.err

#Use strict mode here because this step has explicit input/output files
set -euo pipefail

#Set variables
project_dir="${PROJECT_DIR}"
script="${project_dir}/slurm/triangle_to_full_phylip.py"
input="${project_dir}/mash_triangle/distances_raw.phylip"
output="${project_dir}/mash_triangle/distances_full.phylip"
timing_file="${project_dir}/timings/03_1_convert.txt"

#Make nessencary directories
mkdir -p "${project_dir}/logs" "$(dirname "${timing_file}")"

start_time=$(date +%s)

#Stop if the converter script was not deployed where it should have been
if [ ! -f "${script}" ]; then
    echo "ERROR: script not found: ${script}"
    exit 1
fi

#Stop if Mash did not produce the raw distance matrix
if [ ! -f "${input}" ]; then
    echo "ERROR: input matrix not found: ${input}"
    exit 1
fi

#Remove stale output so downstream RapidNJ cannot accidentally consume an old matrix
rm -f "${output}"

#Conversion
python3 "${script}" "${input}" "${output}"

end_time=$(date +%s)
runtime=$((end_time - start_time))

#Record timing and data from this step
{
    echo "Step: 03_convert_triangle_to_full"
    echo "Started:  $(date -d @${start_time})"
    echo "Ended:    $(date -d @${end_time})"
    echo "runtime:  ${runtime} sec"
} > "${timing_file}"
