# Concept list (study team only)

> **Data partners do not need to run anything in this folder.** It documents how the concept list in `diagnostics/general_concepts.sql` was built.

`concepts_generator.sql` takes the codes from the KLiNSIGHT protocol (ICD-10, ATC, OPS, SNOMED, LOINC; part 1 of the file) and finds their OMOP concepts in a vocabulary: the concepts themselves, their standard targets ("Maps to") and, for ATC, SNOMED and the cohort concepts, their descendants. Drugs are restricted to ATC and RxNorm / RxNorm Extension ingredients. Local concepts (IDs from 2,000,000,000) are left out.

Use a vocabulary that contains all vocabularies relevant for the participating countries, so that the list is internationally valid.

| File | Purpose |
|------|---------|
| `concepts_generator.sql` | Code list and generator query (PostgreSQL) |
| `build_concept_list.R` | Runs the generator with the `.env` settings and writes the results |

## How to run

```r
setwd("~/Documents/klinsight-feasibility-assessment")
source("diagnostics/concept_list/build_concept_list.R")
```

The vocabulary schema is taken from `VOCAB_SCHEMA` in `.env` (default: `CDM_SCHEMA`). Results go to `output/diagnostics/concept_list/`:

- `concepts_insert.sql`: the insert statement with all concept IDs
- `generator_codes_ohne_treffer.csv`: codes without a match (ideally empty)
- `generator_verteilung.csv`, `generator_anzahl.csv`: where the concepts come from, total count
- `generator_gegencheck.csv`: every concept with name, domain, vocabulary and origin, for review

To put the new list into `diagnostics/general_concepts.sql`, set `updateGeneralConcepts <- TRUE` in the script. Only the insert block is replaced. Review the diff before committing.
