# StrainSeeker

## StrainSeeker Database Update Pipeline

This repository contains an automated pipeline for updating the k-mer database of StrainSeeker, a bacterial strain identification tool developed at the University of Tartu.

The pipeline downloads current RefSeq bacterial genomes, constructs a guide tree, and builds a ready-to-use StrainSeeker database — all automatically as SLURM jobs.

This pipeline is part of the University of Tartu bioinformatics bachelor's thesis **"Optimization, database updating and automation of the bacterial strain identification tool StrainSeeker"** (Hendrik Peru, 2026).

## Table of Contents

* [Repository structure](#repository-structure)
* [Requirements](#requirements)
* [Installation](#installation)
* [Pipeline steps](#pipeline-steps)
* [Configuration and execution](#configuration-and-execution)
* [Using StrainSeeker for identification](#using-strainseeker-for-identification)
* [Changes compared to the original](#changes-compared-to-the-original)
* [License and references](#license-and-references)

## Repository structure

```text
.
├── README.md
├── LICENSE
├── builder.pl                  # Database building (MODIFIED, see below)
├── seeker.pl                   # Database search (StrainSeeker original, minor fix)
├── cov.R                       # Coverage calculation (StrainSeeker original)
├── oe.R                        # Observed/expected statistics (StrainSeeker original)
└── slurm/
    ├── 01_download.slurm           # RefSeq genome download
    ├── 02_mash_triangle.slurm      # Similarity matrix computation
    ├── 03_1_converter.slurm        # Convert triangular matrix to full matrix
    ├── 03_2_rapidnj.slurm          # Phylogenetic tree construction
    ├── 04_builder.slurm            # Database building
    ├── run_pipeline_cron.sh        # Full pipeline launcher (for cron)
    └── triangle_to_full_phylip.py  # Helper for matrix conversion
```

## Requirements

The pipeline is designed for a SLURM-based HPC cluster. It was tested on the University of Tartu UTHPC (Rocket) cluster with the following resources:

* up to 900 GB memory (`long` partition for database building)
* 96 threads on compute nodes
* RAM-backed `/dev/shm` with at least 300 GB for large k-mer unions

### Required external tools

These must be installed separately. They are not included in this repository.

| Tool              | Purpose                                                                    | Source                                                       |
| ----------------- | -------------------------------------------------------------------------- | ------------------------------------------------------------ |
| GenomeTester4     | k-mer creation and comparison (`glistmaker`, `glistcompare`, `glistquery`, `gdistribution`) | [GenomeTester4](https://github.com/bioinfo-ut/GenomeTester4) |
| NCBI datasets CLI | RefSeq genome download                                                     | [NCBI Datasets](https://www.ncbi.nlm.nih.gov/datasets/)      |
| Mash              | Similarity matrix computation                                              | [Mash](https://github.com/marbl/Mash)                        |
| RapidNJ           | Phylogenetic tree construction                                             | [RapidNJ](https://birc.au.dk/software/rapidnj/)              |
| Perl 5.x          | Running `builder.pl` and `seeker.pl`                                       | `Getopt::Long` module                                        |
| Python 3.x        | Matrix conversion                                                          | `numpy`, `pandas`                                            |
| R                 | `cov.R` and `oe.R` statistical calculations                                | `Rscript`                                                    |

## Installation

Clone this repository onto the HPC cluster:

```bash
git clone https://github.com/HendrikPeru/StrainSeeker.git
cd StrainSeeker
```

Compile and install the GenomeTester4 binaries into the same directory as `builder.pl` and `seeker.pl`. They are referenced by relative path, for example `./glistmaker`.

```bash
git clone https://github.com/bioinfo-ut/GenomeTester4.git
cd GenomeTester4/src
make
cp glistmaker glistcompare glistquery gdistribution ../../
cd ../..
chmod +x glistmaker glistcompare glistquery gdistribution
```

Make sure the remaining external tools — Mash, RapidNJ, and NCBI datasets CLI — are available on your `PATH`.

## Pipeline steps

| Step | Script                   | Approx. duration | Output                                           |
| ---- | ------------------------ | ---------------- | ------------------------------------------------ |
| 1    | `01_download.slurm`      | ~24 h            | RefSeq genomes (`genomes/ss_fna/`)               |
| 2    | `02_mash_triangle.slurm` | ~24 h            | Lower-triangular matrix (`distances_raw.phylip`) |
| 3.1  | `03_1_converter.slurm`   | ~1 h             | Full matrix (`distances_full.phylip`)            |
| 3.2  | `03_2_rapidnj.slurm`     | ~24 h            | Phylogenetic tree (`tree.nwk`)                   |
| 4    | `04_builder.slurm`       | 3–10 days        | Ready-to-use database (`ss_db/`)                 |

## Configuration and execution

All scripts use the environment variable `PROJECT_DIR`, which points to the project directory.

This directory must contain the `slurm/` subfolder. The working directories `genomes/`, `mash_triangle/`, `rapidnj/`, `logs/`, `timings/`, and `ss_db/` are created there during the run.

### Manual execution

```bash
export PROJECT_DIR=/your/project/directory
bash slurm/run_pipeline_cron.sh
```

The script submits all five SLURM jobs as a dependency chain. Each subsequent step starts only if the previous one finished successfully.

The `PROJECT_DIR` variable is passed to every job with `--export=ALL`.

### Automated execution with cron

To keep the StrainSeeker database reasonably up to date while also accounting for the long database building time, the pipeline can be scheduled to run every three months.

This interval follows the intended RefSeq database update cycle used in this pipeline and leaves sufficient time for the database construction step, which may take several days for large RefSeq bacterial genome sets.

To edit the cron table:

```bash
crontab -e
```

Add the following line, replacing the paths with your own:

```cron
0 2 1 */3 * PROJECT_DIR=/your/project/directory /your/path/slurm/run_pipeline_cron.sh >> /your/project/directory/logs/cron.log 2>&1
```

## Using StrainSeeker for identification

Once the database is built, bacterial strains can be identified from a sample using `seeker.pl`:

```bash
perl seeker.pl \
    -d ss_db \
    -i sample_1.fastq \
    -i sample_2.fastq \
    -o result.txt
```

Parameters:

| Parameter | Description                                      |
| --------- | ------------------------------------------------ |
| `-d`      | Database directory, output of `04_builder.slurm` |
| `-i`      | Input file; use `-i` twice for paired-end reads  |
| `-o`      | Output file                                      |

`seeker.pl` calls `cov.R` and `oe.R` for statistical calculations, so these files must be located in the same directory.

## Changes compared to the original

This work modified two files from the original StrainSeeker. Without these changes it would not have been possible to build a database of 67 097 bacterial genomes in a reasonable time. With the unmodified version, building was projected to take approximately 215 days.

### `builder.pl`

The k-mer union file is placed in the `/dev/shm` RAM cache during the elimination step.

This significantly reduces the input/output bottleneck on the shared GPFS filesystem, since many parallel processes read the union file simultaneously.

Before using `/dev/shm`, the script checks whether it has enough free space. If not, it falls back to regular disk.

Combined with leaf pre-reduction, this achieved an approximately 70-fold speedup in database building.

### `seeker.pl`

A temporary-directory cleanup bug was fixed.

The original script used:

```bash
rm $tmp_subroots/*
```

This exceeded the Linux command-line argument limit when the database contained tens of thousands of nodes and therefore tens of thousands of temporary files.

It was replaced with:

```bash
rm -rf $tmp_subroots
```

This removes the directory in a single operation regardless of the number of files.

The files `cov.R` and `oe.R` are unmodified StrainSeeker original files by Roosaare et al. 2017. They are included here for convenience so that the pipeline can be run from a single repository.

This pipeline uses the StrainSeeker v1.2-compatible seeker.pl, which relies on gdistribution for k-mer frequency calculations. The gmer_counter and gmer_caller binaries required by StrainSeeker v1.5 are not needed.

## License and references

StrainSeeker is licensed under the BSD 3-Clause license.

This repository follows the same license. See the [`LICENSE`](LICENSE) file.

The original code and copyright belong to the StrainSeeker authors.

## References

Roosaare, M., Vaher, M., Kaplinski, L., Möls, M., Andreson, R., Lepamets, M., Kõressaar, T., Naaber, P., Kõljalg, S., & Remm, M. (2017). StrainSeeker: fast identification of bacterial strains from raw sequencing reads using user-provided guide trees. *PeerJ*, 5, e3353.
https://doi.org/10.7717/peerj.3353

Kaplinski, L., Lepamets, M., & Remm, M. (2015). GenomeTester4: a toolkit for performing basic set operations — union, intersection and complement on k-mer lists. *GigaScience*, 4, 58.
https://doi.org/10.1186/s13742-015-0097-y

Original StrainSeeker: https://github.com/bioinfo-ut/StrainSeeker
