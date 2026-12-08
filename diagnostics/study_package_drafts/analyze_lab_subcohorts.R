library(FeatureExtraction)
library(dplyr)

# --- Labor-Concepts (Standard-LOINC, Serum/Plasma) aus der KLiNSIGHT-Liste -----

labGroups <- list(
  FSH                      = c(3023323, 3006361, 42529215),
  LH                       = c(3009214, 3004675, 42529220, 3036078),
  testosterone_total       = c(3008893, 3049555, 42529564, 1092223, 3017446, 42868713, 42529563),
  testosterone_free        = c(3016049, 3966536, 3049823, 3018301, 42868714, 3036664, 36032269),
  testosterone_bioavailable= c(3015222, 3030187, 3038571),
  SHBG                     = c(3011099, 3004248),
  estradiol                = c(3025285, 3035801, 42529213, 3026725, 43534046, 42529214),
  inhibin_B                = c(3045781, 40760059, 3009325),
  AMH                      = c(3047826, 42529221, 3049799, 42529222)
)
labIds    <- unlist(labGroups, use.names = FALSE)
labLookup <- data.frame(conceptId = labIds,
                        labGroup  = rep(names(labGroups), lengths(labGroups)))

subsetIds <- 1001:1006
ageLabels <- data.frame(cohortDefinitionId = subsetIds,
                        ageGroup = c("0-9", "10-14", "15-17", "18-29", "30-49", "50+"))

# --- Lab features -------------------------------------------------------------

labSettings <- createTemporalCovariateSettings(
  useMeasurementValue         = TRUE,   # Werteverteilung pro Concept und Einheit
  useMeasurementRangeGroup    = TRUE,   # unter / im / über dem Normbereich
  temporalStartDays           = c(-30, 1),
  temporalEndDays             = c( 30, 365),
  includedCovariateConceptIds = labIds,
  addDescendantsToInclude     = FALSE
)

labData <- getDbCovariateData(
  connectionDetails    = connectionDetails,
  cdmDatabaseSchema    = cdmDatabaseSchema,
  cohortDatabaseSchema = cohortDatabaseSchema,
  cohortTable          = "insight_cohort",
  cohortIds            = subsetIds,
  covariateSettings    = labSettings,
  aggregated           = TRUE
)

ref <- labData$covariateRef |>
  collect() |>
  inner_join(labLookup, by = "conceptId") |>     # nur die Hormone, mit Gruppenname
  select(covariateId, conceptId, labGroup, covariateName)
times <- labData$timeRef |> collect()

# --- Export mit Datenschutzregeln ---------------------------------------------

labValues <- labData$covariatesContinuous |>
  collect() |>
  inner_join(ref, by = "covariateId") |>
  inner_join(times, by = "timeId") |>
  inner_join(ageLabels, by = "cohortDefinitionId") |>
  filter(countValue >= 10) |>
  transmute(labGroup, ageGroup, conceptId, covariateName, startDay, endDay,
            persons = countValue, mean = averageValue, sd = standardDeviation,
            p10 = p10Value, p25 = p25Value, median = medianValue, p75 = p75Value, p90 = p90Value) |>
  arrange(labGroup, startDay, ageGroup)

labRanges <- labData$covariates |>
  collect() |>
  inner_join(ref, by = "covariateId") |>
  inner_join(times, by = "timeId") |>
  inner_join(ageLabels, by = "cohortDefinitionId") |>
  transmute(labGroup, ageGroup, conceptId, covariateName, startDay, endDay,
            persons = ifelse(sumValue > 0 & sumValue < 5, -5, sumValue)) |>
  arrange(labGroup, startDay, ageGroup)

dir.create("output/study", recursive = TRUE, showWarnings = FALSE)
write.csv(labValues, "output/study/lab_values_by_age.csv", row.names = FALSE)
write.csv(labRanges, "output/study/lab_ranges_by_age.csv", row.names = FALSE)
message("Written: ", nrow(labValues), " value rows, ", nrow(labRanges), " range rows")