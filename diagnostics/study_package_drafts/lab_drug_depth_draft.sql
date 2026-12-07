-- ============================================================================
-- DRAFT for the KLiNSIGHT study package, NOT part of the pre-study diagnostics.
-- Depth of lab and drug data (units, numeric values, reference ranges, drug
-- mapping level, testosterone route). Taken out of general_concepts.sql on
-- 2026-12-07; to be adapted to the KS cohort (restrict to cohort members).
-- Needs the temp table "concepts" from general_concepts.sql in the same session.
--
-- Data depth for the KLiNSIGHT concepts
-- Lab and drug data are read from the Achilles results (fast). If Achilles is
-- not available in the search_path, these two queries return no rows.
-- Counts of 1-4 are reported as -5.
-- ============================================================================

analyze concepts;

-- Lab data per measurement concept and unit (Achilles 1807, 1815, 1818):
-- records, records with a numeric value, records with a numeric value and a
-- reference range (Achilles 1818: below, within or above range; not "Other")
-- csv: achilles_lab
select measurement_concept_id,
       measurement_concept_name,
       unit_concept_id,
       unit_concept_name,
       case when n_records between 1 and 4 then -5 else n_records end                 as n_records,
       case when n_value_as_number between 1 and 4 then -5 else n_value_as_number end as n_value_as_number,
       case when n_with_range between 1 and 4 then -5 else n_with_range end           as n_value_with_range
from xmltable('/table/row' passing (
  case when exists (select 1 from information_schema.tables
                    where table_schema = any (current_schemas(false)) and table_name = 'achilles_results')
        and exists (select 1 from information_schema.tables
                    where table_schema = any (current_schemas(false)) and table_name = 'achilles_results_dist')
  then query_to_xml('
    with rec as (select stratum_1, stratum_2, count_value from achilles_results
                 where analysis_id = 1807 and stratum_1 in (select concept_id::text from concepts)),
         num as (select stratum_1, stratum_2, count_value from achilles_results_dist
                 where analysis_id = 1815),
         rng as (select stratum_1, stratum_2, sum(count_value) as count_value from achilles_results
                 where analysis_id = 1818 and stratum_3 <> ''Other''
                 group by stratum_1, stratum_2)
    select r.stratum_1::bigint as measurement_concept_id, c.concept_name as measurement_concept_name,
           r.stratum_2 as unit_concept_id, u.concept_name as unit_concept_name,
           r.count_value as n_records,
           coalesce(v.count_value, 0) as n_value_as_number,
           coalesce(g.count_value, 0) as n_with_range
    from rec r
    join concept c on c.concept_id = r.stratum_1::bigint
    left join concept u on u.concept_id = nullif(r.stratum_2, '''')::bigint
    left join num v on v.stratum_1 = r.stratum_1 and v.stratum_2 = r.stratum_2
    left join rng g on g.stratum_1 = r.stratum_1 and g.stratum_2 = r.stratum_2
    order by 1, r.count_value desc', false, false, '')
  end)
  columns measurement_concept_id   bigint path 'measurement_concept_id',
          measurement_concept_name text   path 'measurement_concept_name',
          unit_concept_id          text   path 'unit_concept_id',
          unit_concept_name        text   path 'unit_concept_name',
          n_records                bigint path 'n_records',
          n_value_as_number        bigint path 'n_value_as_number',
          n_with_range             bigint path 'n_with_range');

-- Drug data per ingredient and level of the mapped drug concept (Achilles 701, 717):
-- drug_concept_class shows how detailed the mapping is (Ingredient only, Clinical Drug
-- with strength, Branded Drug, ...); records and records with a quantity.
-- csv: achilles_drug
select ingredient_concept_id,
       ingredient_name,
       drug_concept_class,
       case when n_records between 1 and 4 then -5 else n_records end             as n_records,
       case when n_with_quantity between 1 and 4 then -5 else n_with_quantity end as n_with_quantity
from xmltable('/table/row' passing (
  case when exists (select 1 from information_schema.tables
                    where table_schema = any (current_schemas(false)) and table_name = 'achilles_results')
        and exists (select 1 from information_schema.tables
                    where table_schema = any (current_schemas(false)) and table_name = 'achilles_results_dist')
  then query_to_xml('
    with rec as (select stratum_1::bigint as drug_concept_id, stratum_1, count_value from achilles_results
                 where analysis_id = 701),
         qty as (select stratum_1, count_value from achilles_results_dist
                 where analysis_id = 717)
    select i.concept_id as ingredient_concept_id, i.concept_name as ingredient_name,
           dc.concept_class_id as drug_concept_class,
           sum(r.count_value) as n_records,
           sum(coalesce(q.count_value, 0)) as n_with_quantity
    from rec r
    join concept_ancestor a on a.descendant_concept_id = r.drug_concept_id
    join concepts l on l.concept_id = a.ancestor_concept_id
    join concept i on i.concept_id = a.ancestor_concept_id and i.concept_class_id = ''Ingredient''
    join concept dc on dc.concept_id = r.drug_concept_id
    left join qty q on q.stratum_1 = r.stratum_1
    group by i.concept_id, i.concept_name, dc.concept_class_id
    order by i.concept_name, dc.concept_class_id', false, false, '')
  end)
  columns ingredient_concept_id bigint path 'ingredient_concept_id',
          ingredient_name       text   path 'ingredient_name',
          drug_concept_class    text   path 'drug_concept_class',
          n_records             bigint path 'n_records',
          n_with_quantity       bigint path 'n_with_quantity');

-- Testosterone: route of administration and record type (not in Achilles, counted
-- directly; restricted to the descendants of the RxNorm ingredient testosterone)
-- csv: testosterone_route
select d.route_concept_id,
       r.concept_name                                    as route_concept_name,
       d.drug_type_concept_id,
       t.concept_name                                    as drug_type_concept_name,
       case when count(*) between 1 and 4 then -5 else count(*) end                                       as n_records,
       case when count(distinct d.person_id) between 1 and 4 then -5 else count(distinct d.person_id) end as n_persons
from concept i
join concept_ancestor a on a.ancestor_concept_id = i.concept_id
join drug_exposure d    on d.drug_concept_id = a.descendant_concept_id
left join concept r     on r.concept_id = d.route_concept_id
left join concept t     on t.concept_id = d.drug_type_concept_id
where i.vocabulary_id = 'RxNorm' and i.concept_class_id = 'Ingredient' and i.concept_code = '10379'
group by d.route_concept_id, r.concept_name, d.drug_type_concept_id, t.concept_name
order by count(*) desc;
