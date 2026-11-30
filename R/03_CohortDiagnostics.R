# ============================================================
# CohortDiagnostics — standalone runner
# ============================================================
#
# Wraps CohortDiagnostics::executeDiagnostics() with all
# relevant modules enabled for INSiGHT feasibility assessment.
# Called directly from codeToRun.R after cohort creation.
#
# Parameters
# ----------
# cohortDefinitionSet  : from CohortGenerator::getCohortDefinitionSet()
# connectionDetails    : DatabaseConnector connection details
# cdmDatabaseSchema    : CDM schema
# cohortDatabaseSchema : cohort table schema
# cohortTable          : cohort table name
# cohortDiagnosticsDir : export folder for all CohortDiagnostics output
# siteId               : site identifier from .env / SITE_ID
# privacyThreshold     : small-cell suppression threshold (default 5)
#
# Output
# ------
#   <cohortDiagnosticsDir>/
#     index_event_breakdown.csv
#     concept.csv
#     visit_context.csv
#     metadata.csv
#     vocabulary.csv
#     … (full CohortDiagnostics export)
# ============================================================

runCohortDiagnostics <- function(cohortDefinitionSet,
                                  connectionDetails,
                                  cdmDatabaseSchema,
                                  cohortDatabaseSchema,
                                  cohortTable,
                                  cohortDiagnosticsDir,
                                  siteId,
                                  minCellCount = 5L) {

  dir.create(cohortDiagnosticsDir, recursive = TRUE, showWarnings = FALSE)

  message("\nRunning: CohortDiagnostics")

  CohortDiagnostics::executeDiagnostics(
    cohortDefinitionSet               = cohortDefinitionSet,
    connectionDetails                 = connectionDetails,
    cdmDatabaseSchema                 = cdmDatabaseSchema,
    cohortDatabaseSchema              = cohortDatabaseSchema,
    cohortTable                       = cohortTable,
    exportFolder                      = cohortDiagnosticsDir,
    databaseId                        = siteId,
    runBreakdownIndexEvents           = TRUE,
    runCohortRelationship             = TRUE,
    runInclusionStatistics            = TRUE,
    runIncludedSourceConcepts         = TRUE,
    runIncidenceRate                  = TRUE,
    runTemporalCohortCharacterization = TRUE,
    runTimeSeries                     = TRUE,
    runOrphanConcepts                 = TRUE,
    runVisitContext                   = TRUE,
    minCellCount                      = minCellCount,
    minCharacterizationMean           = 0 # Prevents rare features from being completely filtered out (default = 0.001):
  )

  message("CohortDiagnostics completed.")
  message("Results saved to: ", cohortDiagnosticsDir)

  invisible(cohortDiagnosticsDir)
}
