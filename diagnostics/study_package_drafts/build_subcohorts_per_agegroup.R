library(CohortGenerator)

# Gewünschte Gruppen (Grenzen jeweils einschließlich)
ageBands <- list(c(0, 9), c(10, 14), c(15, 17), c(18, 29), c(30, 49), c(50, 150))

for (i in seq_along(ageBands)) {
  band <- ageBands[[i]]
  subsetDef <- createCohortSubsetDefinition(
    name            = paste0("age ", band[1], "-", band[2]),
    definitionId    = i,
    subsetOperators = list(createDemographicSubsetOperator(ageMin = band[1], ageMax = band[2]))
  )
  cohortDefinitionSet <- addCohortSubsetDefinition(cohortDefinitionSet, subsetDef,
                                                   targetCohortIds = 1, # KLiNSIGHT_basicCohort
                                                   overwriteExisting = TRUE)   
}

subsetIds <- 1000 + seq_along(ageBands)   # 1001 ... 1006

generateCohortSet(connectionDetails    = connectionDetails,
                  cdmDatabaseSchema    = cdmDatabaseSchema,
                  cohortDatabaseSchema = cohortDatabaseSchema,
                  cohortTableNames     = getCohortTableNames(cohortTable = "insight_cohort"),
                  cohortDefinitionSet  = cohortDefinitionSet)

counts <- getCohortCounts(connectionDetails    = connectionDetails,
                          cohortDatabaseSchema = cohortDatabaseSchema,
                          cohortTable          = "insight_cohort",
                          cohortIds            = subsetIds,
                          cohortDefinitionSet  = cohortDefinitionSet)

counts$cohortSubjects <- ifelse(counts$cohortSubjects > 0 & counts$cohortSubjects < 5,
                                -5, counts$cohortSubjects)
