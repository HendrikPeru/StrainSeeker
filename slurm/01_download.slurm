#!/bin/bash
#SBATCH --job-name=01_download
#SBATCH --partition=main
#SBATCH --cpus-per-task=8
#SBATCH --mem=64G
#SBATCH --time=24:00:00
#SBATCH --output=01_download_%j.out
#SBATCH --error=01_download_%j.err

#Exit on command errors and failed pipeline commands
set -eo pipefail

#Set variables
project_dir="${PROJECT_DIR}"
work_dir="${project_dir}/genomes"
fna_dir="${project_dir}/genomes/ss_fna"
assembly_summary="${project_dir}/assembly_summary_refseq.txt"
timing_file="${project_dir}/timings/01_download.txt"

#Make nessencary directories
mkdir -p "${work_dir}" "${fna_dir}" "$(dirname "${timing_file}")" \
         "${project_dir}/logs"

start_time=$(date +%s)

cd "${work_dir}"

#Save the RefSeq bacterial assembly summary file
wget -q -O "${assembly_summary}" \
    https://ftp.ncbi.nlm.nih.gov/genomes/refseq/bacteria/assembly_summary.txt

#Download complete/chromosome-level bacterial RefSeq genomes using NCBI Datasets
datasets download genome taxon "bacteria" \
    --assembly-level complete,chromosome \
    --assembly-source RefSeq \
    --dehydrated \
    --exclude-atypical \
    --include genome \
    --filename "${work_dir}/refseq_bacteria.zip"

#Rehydrate the dehydrated package
unzip -q -o "${work_dir}/refseq_bacteria.zip" -d "${work_dir}/refseq_unpacked"

datasets rehydrate \
    --directory "${work_dir}/refseq_unpacked" \
    --max-workers "${SLURM_CPUS_PER_TASK:-4}"

#Copy each downloaded genome into the directory consumed for Mash and builder.pl
count=0
find "${work_dir}/refseq_unpacked" \( -name "GCF_*.fna" -o -name "GCF_*.fna.gz" \) | while read -r f; do
    accession=$(basename "$(dirname "$f")")
    if [[ "$f" == *.gz ]]; then
        gunzip -c "$f" > "${fna_dir}/${accession}.fna"
    else
        cp "$f" "${fna_dir}/${accession}.fna"
    fi
    count=$((count + 1))
done

#Count final .fna files after extraction
genome_count=$(ls -1 "${fna_dir}"/*.fna 2>/dev/null | wc -l)

#Remove temporary Datasets output to save space
rm -rf "${work_dir}/refseq_unpacked" "${work_dir}/refseq_bacteria.zip"

end_time=$(date +%s)
runtime=$((end_time - start_time))

#Record timing and data from this step
{
    echo "Step: 01_download"
    echo "Started:  $(date -d @${start_time})"
    echo "Ended:    $(date -d @${end_time})"
    echo "Runtime:  ${runtime} sec"
    echo "Genomes:  ${genome_count}"
} > "${timing_file}"