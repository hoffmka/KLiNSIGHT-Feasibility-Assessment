# ==============================================================================
# KLiNSIGHT – Diagnostics: run Achilles and the Data Quality Dashboard (DQD)
# ==============================================================================
# Only needed if Achilles / DQD have not yet been run on the current data.
# Step 1: Achilles – results are written to the results schema
#                    (achilles_results, achilles_analysis), read by metadata.sql.
# Step 2: DQD      – results are written to a JSON file in
#                    output/diagnostics/<SITE_ID>_achilles_dqd.
# Run from the Study Package folder (as codeToRun.R); the configuration is read
# from .env (see diagnostics/README.md). KLiNSIGHT only. Requires write access to the results schema.
# Both steps can take several hours on large databases.

# setwd("~/Documents/klinsight-feasibility-assessment")

# Achilles and DQD are not part of renv.lock; install once with:
# renv::install("OHDSI/Achilles")
# renv::install("OHDSI/DataQualityDashboard")

library(DatabaseConnector)
library(dotenv)

# ---- Configuration (from .env) -------------------------------------------------

load_dot_env()

site          <- Sys.getenv("SITE_ID", Sys.getenv("SITE", "SITE"))
cdmSchema     <- Sys.getenv("CDM_SCHEMA")
vocabSchema   <- Sys.getenv("VOCAB_SCHEMA", cdmSchema)
resultsSchema <- Sys.getenv("RESULTS_SCHEMA", Sys.getenv("COHORT_SCHEMA"))   # write access needed
cdmVersion    <- Sys.getenv("CDM_VERSION", "5.4")                            # "5.3" or "5.4"

numThreads  <- 1          # increase to speed up, if the server allows
runAchilles <- TRUE       # set to FALSE if Achilles is up to date
runDqd      <- TRUE       # set to FALSE if DQD is up to date

connectionDetails <- createConnectionDetails(
  dbms         = Sys.getenv("DB_DBMS"),
  server       = Sys.getenv("DB_SERVER"),
  port         = Sys.getenv("DB_PORT"),
  user         = Sys.getenv("DB_USER"),
  password     = Sys.getenv("DB_PASSWORD"),
  pathToDriver = Sys.getenv("DB_PATHTODRIVER", "jdbcDrivers")
)

# ---- No changes needed below this line ---------------------------------------

outputDir <- file.path("output", "diagnostics", paste0(site, "_achilles_dqd"))
dir.create(outputDir, recursive = TRUE, showWarnings = FALSE)

# Source name as entered in CDM_SOURCE (falls back to the site abbreviation)
con <- DatabaseConnector::connect(connectionDetails)
sourceName <- tryCatch(
  DatabaseConnector::querySql(con, paste0("select cdm_source_name from ", cdmSchema, ".cdm_source"))[1, 1],
  error = function(e) NA)
DatabaseConnector::disconnect(con)
if (is.null(sourceName) || is.na(sourceName) || sourceName == "") sourceName <- site
message("Source name: ", sourceName)

# Step 1: Achilles
if (runAchilles) {
  Achilles::achilles(
    connectionDetails     = connectionDetails,
    cdmDatabaseSchema     = cdmSchema,
    resultsDatabaseSchema = resultsSchema,
    vocabDatabaseSchema   = vocabSchema,
    sourceName            = sourceName,
    cdmVersion            = cdmVersion,
    numThreads            = numThreads,
    outputFolder          = file.path(outputDir, "achilles")
  )
}

# Step 2: Data Quality Dashboard
if (runDqd) {
  dqdFile <- paste0(site, "_dqd_results.json")
  DataQualityDashboard::executeDqChecks(
    connectionDetails     = connectionDetails,
    cdmDatabaseSchema     = cdmSchema,
    resultsDatabaseSchema = resultsSchema,
    vocabDatabaseSchema   = vocabSchema,
    cdmSourceName         = sourceName,
    cdmVersion            = cdmVersion,
    numThreads            = numThreads,
    outputFolder          = outputDir,
    outputFile            = dqdFile,
    writeToTable          = TRUE        # also stores results in <resultsSchema>.dqdashboard_results
  )
  message("DQD results: ", normalizePath(file.path(outputDir, dqdFile)))
  # To view the results locally in the browser:
  # DataQualityDashboard::viewDqDashboard(file.path(outputDir, dqdFile))
}

message("Done. Please upload ", file.path(outputDir, paste0(site, "_dqd_results.json")),
        " to your KLiNSIGHT upload share.")
