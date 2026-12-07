-- ============================================================================
-- KLiNSIGHT – Site metadata (data readiness)
-- ============================================================================
-- Collects CDM and vocabulary versions, key figures of the data source,
-- the share of unmapped records per domain, and whether Achilles has been run.
-- Runs with sql_wrapper.R or directly, e.g. in DBeaver.
-- Two result tables:
--   metadata_cdm_source   what the site has entered in CDM_SOURCE
--   metadata_data_source  what is derived from the database itself, incl. Achilles status
-- Only aggregated, database-wide figures are returned; no patient-level data.
-- Counting reads several CDM tables completely and may take a few minutes
-- at large sites (mainly MEASUREMENT).
-- Dialect: PostgreSQL, OMOP CDM 5.3 and 5.4.
-- ============================================================================

-- ADJUST: Achilles results schema first, then CDM / vocabulary schema
set search_path to cds_results, cds_cdm, public;


-- csv: metadata_cdm_source
-- Entries in CDM_SOURCE as maintained by the site (no row if CDM_SOURCE is empty)
select cs.cdm_source_name,
       cs.cdm_source_abbreviation,
       cs.cdm_holder,
       cs.source_release_date,
       cs.cdm_release_date,
       cs.cdm_version,
       cs.vocabulary_version
from cdm_source cs;


-- csv: metadata_data_source
-- Versions derived from the database itself, key figures, mapping coverage and
-- Achilles status (always exactly one row, independent of CDM_SOURCE)
select
       -- CDM version derived from the table structure (5.4 renamed
       -- admitting_source_concept_id to admitted_from_concept_id and added EPISODE)
       (select case
                 when exists (select 1 from information_schema.columns
                              where table_schema = any (current_schemas(false))
                                and table_name = 'visit_occurrence'
                                and column_name = 'admitted_from_concept_id')
                  and exists (select 1 from information_schema.tables
                              where table_schema = any (current_schemas(false))
                                and table_name = 'episode')
                   then '5.4'
                 when exists (select 1 from information_schema.columns
                              where table_schema = any (current_schemas(false))
                                and table_name = 'visit_occurrence'
                                and column_name = 'admitting_source_concept_id')
                   then '5.3'
                 else 'unknown'
               end)                                                              as cdm_version_structure,
       -- Vocabulary version as loaded in the VOCABULARY table
       (select v.vocabulary_version from vocabulary v where v.vocabulary_id = 'None') as vocabulary_version_table,
       -- Key figures of the data source (8507 = standard concept for MALE)
       (select count(*) from person)                                             as persons_total,
       (select count(*) from person where gender_concept_id = 8507)              as persons_male,
       (select count(distinct person_id) from observation_period)                as persons_with_observation_period,
       (select count(distinct op.person_id)
          from observation_period op
          join person p on p.person_id = op.person_id
         where p.gender_concept_id = 8507)                                       as persons_male_with_observation_period,
       (select min(observation_period_start_date) from observation_period)       as observation_period_first_start,
       (select max(observation_period_end_date)   from observation_period)       as observation_period_last_end,
       (select count(distinct person_id) from visit_occurrence)                  as persons_with_visit,
       (select max(visit_start_date) from visit_occurrence)                      as last_visit_date,
       (select count(*) from death)                                              as deaths,
       -- Mapping coverage: share of records without a standard concept (concept_id = 0);
       -- empty if the table contains no records
       (select round(100.0 * count(*) filter (where condition_concept_id = 0)
                     / nullif(count(*), 0), 1) from condition_occurrence)        as pct_conditions_unmapped,
       (select round(100.0 * count(*) filter (where drug_concept_id = 0)
                     / nullif(count(*), 0), 1) from drug_exposure)               as pct_drugs_unmapped,
       (select round(100.0 * count(*) filter (where measurement_concept_id = 0)
                     / nullif(count(*), 0), 1) from measurement)                 as pct_measurements_unmapped,
       (select round(100.0 * count(*) filter (where procedure_concept_id = 0)
                     / nullif(count(*), 0), 1) from procedure_occurrence)        as pct_procedures_unmapped,
       -- Achilles: has it been run, version, run date and size of the results.
       -- ACHILLES_RESULTS is only queried if the table exists; otherwise the fields stay
       -- empty instead of raising an error. The Achilles results schema must be in the
       -- search_path. Version and run date come from Achilles analysis 0 (stratum_2 / stratum_3).
       (select exists (select 1 from information_schema.tables
                       where table_schema = any (current_schemas(false))
                         and table_name = 'achilles_results'))                   as achilles_available,
       case when exists (select 1 from information_schema.tables
                         where table_schema = any (current_schemas(false))
                           and table_name = 'achilles_results')
            then (xpath('/row/v/text()', query_to_xml(
                   'select stratum_2 as v from achilles_results where analysis_id = 0 limit 1',
                   false, true, '')))[1]::text
       end                                                                       as achilles_version,
       case when exists (select 1 from information_schema.tables
                         where table_schema = any (current_schemas(false))
                           and table_name = 'achilles_results')
            then (xpath('/row/v/text()', query_to_xml(
                   'select stratum_3 as v from achilles_results where analysis_id = 0 limit 1',
                   false, true, '')))[1]::text
       end                                                                       as achilles_run_date,
       case when exists (select 1 from information_schema.tables
                         where table_schema = any (current_schemas(false))
                           and table_name = 'achilles_results')
            then (xpath('/row/v/text()', query_to_xml(
                   'select count(*) as v from achilles_results',
                   false, true, '')))[1]::text::bigint
       end                                                                       as achilles_result_rows,
       version()     as database_version,
       current_date  as query_date;


-- Mortality data: deaths, how many have a cause of death, and whether conditions
-- are recorded in the year before death. Counts of 1-4 are reported as -5.
-- csv: metadata_death
select case when deaths between 1 and 4 then -5 else deaths end                                  as deaths,
       case when with_cause_concept between 1 and 4 then -5 else with_cause_concept end          as deaths_with_cause_concept,
       case when with_cause_source between 1 and 4 then -5 else with_cause_source end            as deaths_with_cause_source,
       case when with_condition_before between 1 and 4 then -5 else with_condition_before end    as deaths_with_condition_365d_before,
       case when deaths >= 5 then first_death_year end                                         as first_death_year,
       case when deaths >= 5 then last_death_year end                                          as last_death_year
from (
  select count(*)                                                                as deaths,
         count(*) filter (where coalesce(de.cause_concept_id, 0) <> 0)          as with_cause_concept,
         count(*) filter (where coalesce(de.cause_source_concept_id, 0) <> 0
                             or nullif(trim(de.cause_source_value), '') is not null) as with_cause_source,
         count(*) filter (where exists (select 1 from condition_occurrence co
                                        where co.person_id = de.person_id
                                          and co.condition_start_date between de.death_date - 365
                                                                          and de.death_date)) as with_condition_before,
         min(extract(year from de.death_date))                                   as first_death_year,
         max(extract(year from de.death_date))                                   as last_death_year
  from death de
) x;
