# KLiNSIGHT – Pre-study diagnostics

> **These are not the KLiNSIGHT study scripts, and they are separate from `codeToRun.R`.**
> This folder contains a preliminary diagnostic that runs *before* the study. It checks whether your OMOP CDM is ready for KLiNSIGHT: are the relevant data **available**, how well are they **mapped** to standard concepts, and which **CDM and vocabulary versions** are in use.

These checks cover **KLiNSIGHT only** (not MAScINSIGHT). No UAC approval or FDPG request is required. Only aggregated figures are returned, no patient-level data.

## Files

| File | Purpose |
|---|---|
| `achilles_dqd.R` | Runs Achilles and the Data Quality Dashboard (DQD), **only if not yet done on your current data** |
| `sql_wrapper.R` | Runs the two SQL scripts below and writes the results as CSV |
| `metadata.sql` | CDM and vocabulary version, size of the database, share of unmapped records, Achilles status, deaths with cause of death |
| `general_concepts.sql` | Occurrence of the concepts relevant to KLiNSIGHT (Klinefelter syndrome, hormones, comorbidities, medication) per source/standard concept pair |

The subfolder [`concept_list/`](concept_list/README.md) shows how the concept list was built. It is for the study team only; data partners do not need to run it.

## How to run

Requirements: PostgreSQL and the packages from `renv::restore()`. For step 1 also install Achilles and DQD (not in `renv.lock`): `renv::install("OHDSI/Achilles")`, `renv::install("OHDSI/DataQualityDashboard")`.

The scripts use the same `.env` as `codeToRun.R`. `SITE_ID` is used in the file names. Optionally add `RESULTS_SCHEMA` (Achilles schema, default: `COHORT_SCHEMA`). Run everything from the Study Package folder:

```r
setwd("~/Documents/klinsight-feasibility-assessment")
source("diagnostics/achilles_dqd.R")   # 1. Achilles + DQD, skip if up to date
source("diagnostics/sql_wrapper.R")    # 2. KLiNSIGHT diagnostics
```

Achilles and DQD can take several hours; `general_concepts.sql` can take an hour or longer on large databases.

## Results

Please upload to your KLiNSIGHT share in the CarusCloud (access is provided after we receive your questionnaire):

- `output/diagnostics/<SITE_ID>_achilles_dqd/<SITE_ID>_dqd_results.json` (or your existing DQD results file)
- the folder `output/diagnostics/<SITE_ID>_results` as ZIP, including the log

Counts from 1 to 4 are reported as -5 in all CSV results. The DQD file does not mask small counts, so please check all files according to your local rules before uploading.

## Contact

Questions or problems: please use the Issues section of this repository.
