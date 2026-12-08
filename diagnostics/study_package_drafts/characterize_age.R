library(FeatureExtraction)
library(dplyr)

# 1. Welche Merkmale? Alter am Index als Zahl und in 5-Jahres-Gruppen
covariateSettings <- createCovariateSettings(
  useDemographicsAge      = TRUE,   # Alter am Index als kontinuierlicher Wert
  useDemographicsAgeGroup = TRUE    # Altersgruppen 0-4, 5-9, 10-14, ...
)

# 2. Für Kohorte 4 berechnen, nur aggregiert (keine Patientendaten)
covariateData <- getDbCovariateData(
  connectionDetails    = connectionDetails,
  cdmDatabaseSchema    = cdmDatabaseSchema,
  cohortDatabaseSchema = cohortDatabaseSchema,
  cohortTable          = "insight_cohort",
  cohortIds            = 1,          # KLiNSIGHT_basiccohort
  covariateSettings    = covariateSettings,
  aggregated           = TRUE
)

# 3a. Verteilung des Alters: Anzahl, Mittelwert, SD, Median, P10, P25, P75, P90
ageDistribution <- covariateData$covariatesContinuous |>
  collect() |>
  select(-minValue, -maxValue)       # Min und Max sind Einzelwerte -> nicht exportieren

# 3b. Anzahl pro Altersgruppe (alle 5 Jahre), kleine Zahlen maskieren
ageGroups <- covariateData$covariates |>
  inner_join(covariateData$covariateRef, by = "covariateId") |>
  collect() |>
  transmute(ageGroup = covariateName,
            persons  = ifelse(sumValue < 5, -5, sumValue))

# 3c. Anzahl pro Altersgruppe (custom), kleine Zahlen maskieren
ageGroupsCustom <- covariateData$covariates |>
  inner_join(covariateData$covariateRef, by = "covariateId") |>
  filter(analysisId == 3) |>                      # 3 = Altersgruppen
  collect() |>
  mutate(lower = as.numeric(sub(".*?(\\d+).*", "\\1", covariateName))) |>
  mutate(ageGroup = cut(lower,
                        breaks = c(0, 10, 15, 30, 50, Inf), right = FALSE,
                        labels = c("0-9", "10-14", "15-29", "30-49", "50+"))) |>
  group_by(ageGroup) |>
  summarise(persons = sum(sumValue)) |>
  mutate(persons = ifelse(persons > 0 & persons < 5, -5, persons))

dir.create("output/study", recursive = TRUE, showWarnings = FALSE)

write.csv(ageDistribution, "output/study/age_distribution.csv", row.names = FALSE)
write.csv(ageGroups,       "output/study/age_groups.csv",       row.names = FALSE)
write.csv(ageGroupsCustom,       "output/study/age_groups_custom.csv",       row.names = FALSE)
