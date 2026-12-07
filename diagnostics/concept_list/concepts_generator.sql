/*
KLiNSIGHT – Generator für die Concept-Liste (einmalig ausführen)
Für die internationale Liste mit einem Athena-Download ausführen, der alle relevanten
Vokabulare enthält (z. B. auch NDC, dm+d, ICD10CM, CPT4, Read), weil die Liste
die Source Concepts aller teilnehmenden Länder abdecken soll.
--------------------------------------------------------------------
Erzeugt die INSERT-Anweisung mit allen Concept IDs. Ausführen mit
diagnostics/concept_list/build_concept_list.R; der Wrapper schreibt die Liste nach
output/diagnostics/concept_list/ und setzt sie auf Wunsch in diagnostics/general_concepts.sql ein.

Teil 1: Code-Liste (ICD-10, ATC, OPS, SNOMED, LOINC-Namen) aus Studienprotokoll
        v1.0 und Rationale. Hier ergänzen oder streichen.
Teil 2: Füllt die Tabelle concepts aus dem LOKALEN Vokabular. Statt einer festen
        ID-Liste wie in general.sql werden die Concept IDs aus den Codes ermittelt,
        damit nichts geraten wird und die lokale Vokabularversion gilt.
        Ergänzt werden nur die Standard-Concepts der Codes ("Maps to") sowie Nachfahren
        für ATC (-> Wirkstoffe) und die Kohorten-Concepts. Kein Rückwärts-Mapping, damit
        keine fremden Vokabulare (z. B. ICD-O, ICD9CM, Read) in die Liste kommen.
Ausgabe: fertige insert-Anweisung für general_concepts.sql.

PostgreSQL; CDM- und Vokabular-Schema müssen im search_path liegen.
Codes mit "prüfen" sind fachlich bzw. bei der Codierung noch zu bestätigen.
*/

-- ============================================================================
-- Schema einstellen: Vokabular-Schema (concept, concept_relationship, concept_ancestor)
-- ============================================================================
set search_path to cds_cdm, public;   -- ANPASSEN: Vokabular-Schema


-- ============================================================================
-- Teil 1: Codes
--   system ICD10  = ICD10 / ICD10GM, concept_code LIKE muster
--                   (ICD10CM-Daten anderer Länder werden über die SNOMED-Standard-Concepts gefunden)
--   system ATC, OPS, SNOMED = concept_code LIKE muster
--   system LOINC  = concept_name beginnt mit muster (LOINC-Komponente)
--   system LOINC-Code = exakter LOINC-Code
--   system ID     = feste OMOP Concept ID (aus Athena, international gleich)
-- ============================================================================
drop table if exists klinsight_codes;
create temp table klinsight_codes (id serial, thema text, system text, muster text);
insert into klinsight_codes (thema, system, muster) values
-- Kohorte (Protokoll Tab. 3) und Vergleichsgruppen aus der Rationale
('Kohorte KS',                       'ICD10',  'Q98.0%'),
('Kohorte KS',                       'ICD10',  'Q98.1%'),
('Kohorte KS',                       'ICD10',  'Q98.4%'),
('Kohorte KS',                       'SNOMED', '405769009'),
('Kohorte KS',                       'SNOMED', '22053006'),
('KS-Variante (prüfen)',             'ICD10',  'Q98.2%'),
('Gonosomen sonst. (Mosaik, 46,XX-Mann)', 'ICD10', 'Q98.3%'),
('Gonosomen sonst. (Mosaik, 46,XX-Mann)', 'ICD10', 'Q98.6%'),
('Gonosomen sonst. (Mosaik, 46,XX-Mann)', 'ICD10', 'Q98.7%'),
('Gonosomen sonst. (Mosaik, 46,XX-Mann)', 'ICD10', 'Q98.8%'),
('Gonosomen sonst. (Mosaik, 46,XX-Mann)', 'ICD10', 'Q98.9%'),
('Vergleich 47,XYY',                 'ICD10',  'Q98.5%'),
('Vergleich 47,XXX u. a. (Q97)',     'ICD10',  'Q97%'),
('Karyotyp-Befund XXY',              'ID',     '4275734'),   -- XXY sex chromosome alteration
('KS-Variante 48,XXYY (Q98.1)',      'ID',     '4300446'),   -- XXYY syndrome
('Kohorte KS (SNOMED non-standard)', 'ID',     '40402342'),  -- XXY Klinefelter's syndrome
('Kohorte KS (SNOMED non-standard)', 'ID',     '40402361'),  -- XXY Klinefelter's syndrome
('Karyotyp',                         'LOINC',  'Karyotype'),
('Karyotyp',                         'LOINC',  'Chromosome analysis'),

-- Hodenfunktion, Pubertät, diagnostische Hinweise (Rationale: Diagnose)
('Testikuläre Dysfunktion / Hypogonadismus', 'ICD10', 'E29%'),
('Hypogonadismus nach Eingriff',     'ICD10',  'E89.5%'),
('Hypopituitarismus (Abgrenzung)',   'ICD10',  'E23.0%'),
('Pubertätsstörung',                 'ICD10',  'E30%'),
('Hochwuchs',                        'ICD10',  'E34.4%'),
('Hodenatrophie',                    'ICD10',  'N50.0%'),
('Gynäkomastie',                     'ICD10',  'N62%'),
('Hodenhochstand',                   'ICD10',  'Q53%'),
('Hypospadie',                       'ICD10',  'Q54%'),
('Sonst. Fehlbildungen männl. Genitale', 'ICD10', 'Q55%'),
('Entwicklungsverzögerung',          'ICD10',  'R62%'),
('Taurodontismus u. a. (prüfen)',    'ICD10',  'K00.2%'),

-- Fertilität
('Infertilität männlich',            'ICD10',  'N46%'),
('Fertilisationsfördernde Maßnahmen','ICD10',  'Z31%'),
('Gonadotropine (hCG/FSH)',          'ATC',    'G03GA%'),
('Ovulationsauslöser (Clomifen)',    'ATC',    'G03GB%'),

-- Metabolisch (Fragestellung Dyslipidämie/Statine)
('Adipositas',                       'ICD10',  'E66%'),
('Dyslipidämie',                     'ICD10',  'E78%'),
('Diabetes mellitus',                'ICD10',  'E10%'),
('Diabetes mellitus',                'ICD10',  'E11%'),
('Diabetes mellitus',                'ICD10',  'E12%'),
('Diabetes mellitus',                'ICD10',  'E13%'),
('Diabetes mellitus',                'ICD10',  'E14%'),
('Hyperinsulinismus',                'ICD10',  'E16%'),
('Erhöhter Blutzucker',              'ICD10',  'R73%'),
('Hyperurikämie / Gicht',            'ICD10',  'E79%'),
('Hyperurikämie / Gicht',            'ICD10',  'M10%'),
('Fettleber',                        'ICD10',  'K76.0%'),
('Vitamin-D-Mangel',                 'ICD10',  'E55%'),

-- Vaskulär (Fragestellung Embolie/Thrombose; Rationale VTE, CVI)
('Lungenembolie',                    'ICD10',  'I26%'),
('Venenthrombose / Phlebitis',       'ICD10',  'I80%'),
('Pfortaderthrombose',               'ICD10',  'I81%'),
('Sonst. venöse Thrombose/Embolie',  'ICD10',  'I82%'),
('Arterielle Embolie/Thrombose',     'ICD10',  'I74%'),
('Varizen untere Extremität',        'ICD10',  'I83%'),
('Chronische venöse Insuffizienz',   'ICD10',  'I87.2%'),
('Postthrombotisches Syndrom',       'ICD10',  'I87.0%'),
('Ulcus cruris',                     'ICD10',  'L97%'),
('Thrombophilie',                    'ICD10',  'D68.5%'),
('Thrombophilie',                    'ICD10',  'D68.6%'),
('Dauerantikoagulation',             'ICD10',  'Z92.1%'),

-- Kardiovaskulär / zerebrovaskulär
('Hypertonie',                       'ICD10',  'I10%'),
('Hypertonie',                       'ICD10',  'I11%'),
('Hypertonie',                       'ICD10',  'I12%'),
('Hypertonie',                       'ICD10',  'I13%'),
('Hypertonie',                       'ICD10',  'I15%'),
('Ischämische Herzkrankheit',        'ICD10',  'I20%'),
('Ischämische Herzkrankheit',        'ICD10',  'I21%'),
('Ischämische Herzkrankheit',        'ICD10',  'I22%'),
('Ischämische Herzkrankheit',        'ICD10',  'I24%'),
('Ischämische Herzkrankheit',        'ICD10',  'I25%'),
('Mitralklappenprolaps',             'ICD10',  'I34.1%'),
('Vorhofflimmern',                   'ICD10',  'I48%'),
('Herzinsuffizienz',                 'ICD10',  'I50%'),
('Zerebrovaskuläre Krankheit',       'ICD10',  'I6%'),
('Atherosklerose / pAVK',            'ICD10',  'I70%'),
('Atherosklerose / pAVK',            'ICD10',  'I73.9%'),
('Angeborene Herzfehler',            'ICD10',  'Q2%'),

-- Knochen
('Osteoporose',                      'ICD10',  'M80%'),
('Osteoporose',                      'ICD10',  'M81%'),
('Osteopenie / Knochendichte',       'ICD10',  'M85.8%'),
('Frakturen (S02, S12 … S92)',       'ICD10',  'S_2%'),
('Frakturen (Wirbelsäule, Rumpf, Extremitäten)', 'ICD10', 'T02%'),
('Frakturen (Wirbelsäule, Rumpf, Extremitäten)', 'ICD10', 'T08%'),
('Frakturen (Wirbelsäule, Rumpf, Extremitäten)', 'ICD10', 'T10%'),
('Frakturen (Wirbelsäule, Rumpf, Extremitäten)', 'ICD10', 'T12%'),
('Stress-/pathologische Fraktur',    'ICD10',  'M84%'),
('Skoliose / Kyphose',               'ICD10',  'M40%'),
('Skoliose / Kyphose',               'ICD10',  'M41%'),
('Knochendichtemessung (prüfen)',    'OPS',    '3-900%'),

-- Psychisch / Neuroentwicklung (Fragestellung Depression, Angst, ASS, ADHS)
('Substanzbezogene Störungen',       'ICD10',  'F1%'),
('Schizophrenie / Psychosen',        'ICD10',  'F2%'),
('Bipolare Störung',                 'ICD10',  'F30%'),
('Bipolare Störung',                 'ICD10',  'F31%'),
('Depression',                       'ICD10',  'F32%'),
('Depression',                       'ICD10',  'F33%'),
('Anhaltende affektive Störung (F34)', 'ICD10', 'F34%'),
('Sonstige/n.n.bez. affektive Störung (Datensatztabelle)', 'ICD10', 'F38%'),
('Sonstige/n.n.bez. affektive Störung (Datensatztabelle)', 'ICD10', 'F39%'),
('Angststörung',                     'ICD10',  'F40%'),
('Angststörung',                     'ICD10',  'F41%'),
('Zwangsstörung',                    'ICD10',  'F42%'),
('Belastungs-/Anpassungsstörung',    'ICD10',  'F43%'),
('Essstörung',                       'ICD10',  'F50%'),
('Störung der Geschlechtsidentität', 'ICD10',  'F64%'),
('Intelligenzminderung',             'ICD10',  'F7%'),
('Sprachentwicklungsstörung',        'ICD10',  'F80%'),
('Schulische Fertigkeiten',          'ICD10',  'F81%'),
('Motorische / kombinierte Entwicklungsstörung', 'ICD10', 'F82%'),
('Motorische / kombinierte Entwicklungsstörung', 'ICD10', 'F83%'),
('Autismus-Spektrum-Störung',        'ICD10',  'F84%'),
('ADHS',                             'ICD10',  'F90%'),
('Verhaltens-/emotionale Störungen Kindheit', 'ICD10', 'F91%'),
('Verhaltens-/emotionale Störungen Kindheit', 'ICD10', 'F92%'),
('Verhaltens-/emotionale Störungen Kindheit', 'ICD10', 'F93%'),
('Verhaltens-/emotionale Störungen Kindheit', 'ICD10', 'F94%'),
('Verhaltens-/emotionale Störungen Kindheit', 'ICD10', 'F95%'),
('Verhaltens-/emotionale Störungen Kindheit', 'ICD10', 'F98%'),
('Emotionale Symptome inkl. Suizidalität (R45.8, unspezifisch)', 'ICD10', 'R45.8%'),
('Absichtliche Selbstbeschädigung (ICD-10-GM X84)', 'ICD10', 'X84%'),
('Suizidversuch',                    'SNOMED', '82313006'),   -- concept_id 4219484
('Psychiatrische Behandlung (prüfen)', 'OPS',  '9-6%'),

-- Neurologie / Schlaf
('Epilepsie',                        'ICD10',  'G40%'),
('Tremor',                           'ICD10',  'G25.0%'),
('Tremor',                           'ICD10',  'R25.1%'),
('Schlafstörung / Schlafapnoe',      'ICD10',  'G47%'),
('Nichtorganische Schlafstörung',    'ICD10',  'F51%'),

-- Schilddrüse / Autoimmun
('Schilddrüsenkrankheit',            'ICD10',  'E00%'),
('Schilddrüsenkrankheit',            'ICD10',  'E01%'),
('Schilddrüsenkrankheit',            'ICD10',  'E02%'),
('Schilddrüsenkrankheit',            'ICD10',  'E03%'),
('Schilddrüsenkrankheit',            'ICD10',  'E04%'),
('Schilddrüsenkrankheit',            'ICD10',  'E05%'),
('Schilddrüsenkrankheit',            'ICD10',  'E06%'),
('Schilddrüsenkrankheit',            'ICD10',  'E07%'),
('Lupus erythematodes',              'ICD10',  'M32%'),
('Rheumatoide Arthritis',            'ICD10',  'M05%'),
('Rheumatoide Arthritis',            'ICD10',  'M06%'),
('Sjögren-Syndrom',                  'ICD10',  'M35.0%'),
('Spondylitis ankylosans',           'ICD10',  'M45%'),
('Zöliakie',                         'ICD10',  'K90.0%'),
('Chronisch-entzündliche Darmerkrankung', 'ICD10', 'K50%'),
('Chronisch-entzündliche Darmerkrankung', 'ICD10', 'K51%'),
('Psoriasis',                        'ICD10',  'L40%'),
('Multiple Sklerose',                'ICD10',  'G35%'),
('Morbus Addison',                   'ICD10',  'E27.1%'),
('Vitiligo',                         'ICD10',  'L80%'),

-- Lunge / Niere
('Chronische Krankheiten untere Atemwege', 'ICD10', 'J4%'),
('Chronische Nierenkrankheit',       'ICD10',  'N18%'),

-- Neoplasien: nur KS-relevante Lokalisationen (keine Onkologie-Gesamtsicht)
('Mammakarzinom (Mann)',             'ICD10',  'C50%'),
('Keimzelltumor Mediastinum',        'ICD10',  'C38%'),
('Hodentumor',                       'ICD10',  'C62%'),
('Prostatakarzinom',                 'ICD10',  'C61%'),
('Lungenkarzinom',                   'ICD10',  'C34%'),
('Hämatologische Neoplasie',         'ICD10',  'C81%'),
('Hämatologische Neoplasie',         'ICD10',  'C82%'),
('Hämatologische Neoplasie',         'ICD10',  'C83%'),
('Hämatologische Neoplasie',         'ICD10',  'C84%'),
('Hämatologische Neoplasie',         'ICD10',  'C85%'),
('Hämatologische Neoplasie',         'ICD10',  'C88%'),
('Hämatologische Neoplasie',         'ICD10',  'C90%'),
('Hämatologische Neoplasie',         'ICD10',  'C91%'),
('Hämatologische Neoplasie',         'ICD10',  'C92%'),
('Hämatologische Neoplasie',         'ICD10',  'C93%'),
('Hämatologische Neoplasie',         'ICD10',  'C94%'),
('Hämatologische Neoplasie',         'ICD10',  'C95%'),
('Hämatologische Neoplasie',         'ICD10',  'C96%'),
('Hypophysenadenom (prüfen)',        'ICD10',  'D35.2%'),

-- Operationen (prüfen)
('Operationen am Hoden inkl. Biopsie/TESE (prüfen)', 'OPS', '5-62%'),
('Operationen an der Mamma, z. B. bei Gynäkomastie (prüfen)', 'OPS', '5-87%'),
('Operationen an der Mamma, z. B. bei Gynäkomastie (prüfen)', 'OPS', '5-88%'),

-- Medikation
('Androgene inkl. Testosteron (TRT)','ATC',    'G03B%'),
('Testosteron (Datensatztabelle)',   'ATC',    'G03BA03'),
('Aromatasehemmer',                  'ATC',    'L02BG%'),
('Antiöstrogene (z. B. Tamoxifen)',  'ATC',    'L02BA%'),
('Lipidsenker inkl. Statine',        'ATC',    'C10%'),
('Statine (Datensatztabelle)',       'ATC',    'C10AA%'),
('Antidiabetika',                    'ATC',    'A10%'),
('Antiadiposita',                    'ATC',    'A08%'),
('Antithrombotika / Antikoagulanzien','ATC',   'B01%'),
('Antihypertensiva',                 'ATC',    'C02%'),
('Diuretika',                        'ATC',    'C03%'),
('Betablocker',                      'ATC',    'C07%'),
('Calciumkanalblocker',              'ATC',    'C08%'),
('RAS-Hemmer',                       'ATC',    'C09%'),
('Herztherapie',                     'ATC',    'C01%'),
('Osteoporosemittel',                'ATC',    'M05%'),
('Vitamin D',                        'ATC',    'A11CC%'),
('Calcium',                          'ATC',    'A12A%'),
('Schilddrüsentherapie',             'ATC',    'H03%'),
('Glukokortikoide',                  'ATC',    'H02%'),
('Antidepressiva',                   'ATC',    'N06A%'),
('Antipsychotika',                   'ATC',    'N05A%'),
('Anxiolytika',                      'ATC',    'N05B%'),
('Hypnotika / Sedativa',             'ATC',    'N05C%'),
('ADHS-Medikation / Psychostimulanzien', 'ATC', 'N06B%'),
('Antiepileptika',                   'ATC',    'N03%'),
('Wachstumshormon',                  'ATC',    'H01AC%'),

-- Labor (LOINC, über Namensanfang der Komponente)
('Labor Testosteron (gesamt/frei/bioverfügbar)', 'LOINC', 'Testosterone'),
('Labor LH',                         'LOINC',  'Lutropin'),
('Labor FSH',                        'LOINC',  'Follitropin'),
('Labor FSH (Datensatztabelle)',     'LOINC-Code', '15067-2'),
('Labor LH (Datensatztabelle)',      'LOINC-Code', '10501-5'),
('Labor SHBG',                       'LOINC',  'Sex hormone binding globulin'),
('Labor Estradiol',                  'LOINC',  'Estradiol'),
('Labor Inhibin B',                  'LOINC',  'Inhibin B'),
('Labor AMH',                        'LOINC',  'Mullerian inhibiting substance'),
('Labor Prolaktin',                  'LOINC',  'Prolactin'),
('Labor hCG',                        'LOINC',  'Choriogonadotropin'),
('Labor TSH',                        'LOINC',  'Thyrotropin'),
('Labor fT4/T4',                     'LOINC',  'Thyroxine'),
('Labor IGF-1',                      'LOINC',  'Insulin-like growth factor'),
('Labor Lipide',                     'LOINC',  'Cholesterol'),
('Labor Lipide',                     'LOINC',  'Triglyceride'),
('Labor HbA1c',                      'LOINC',  'Hemoglobin A1c'),
('Labor Glukose',                    'LOINC',  'Glucose'),
('Labor Insulin',                    'LOINC',  'Insulin'),
('Labor Hämoglobin / Hämatokrit',    'LOINC',  'Hemoglobin ['),
('Labor Hämoglobin / Hämatokrit',    'LOINC',  'Hematocrit'),
('Labor D-Dimer',                    'LOINC',  'Fibrin D-dimer'),
('Labor Vitamin D',                  'LOINC',  '25-Hydroxyvitamin D'),
('Labor Calcium / AP / PTH',         'LOINC',  'Calcium'),
('Labor Calcium / AP / PTH',         'LOINC',  'Alkaline phosphatase'),
('Labor Calcium / AP / PTH',         'LOINC',  'Parathyrin'),
('Labor Leber',                      'LOINC',  'Alanine aminotransferase'),
('Labor Leber',                      'LOINC',  'Aspartate aminotransferase'),
('Labor Leber',                      'LOINC',  'Gamma glutamyl transferase'),
('Labor Niere',                      'LOINC',  'Creatinine'),
('Labor PSA',                        'LOINC',  'Prostate specific Ag'),
('Vitalparameter',                   'LOINC',  'Body mass index'),
('Vitalparameter',                   'LOINC',  'Body weight'),
('Vitalparameter',                   'LOINC',  'Body height'),
('Vitalparameter',                   'LOINC',  'Waist circumference'),
('Vitalparameter',                   'LOINC',  'Systolic blood pressure'),
('Vitalparameter',                   'LOINC',  'Diastolic blood pressure');

-- ============================================================================
-- Teil 2: concepts aus dem lokalen Vokabular füllen
-- ============================================================================
-- 2a: Concepts zu den Codes
drop table if exists klinsight_treffer;
create temp table klinsight_treffer as
select k.id, c.concept_id from klinsight_codes k
join concept c on c.vocabulary_id in ('ICD10','ICD10GM') and c.concept_code like k.muster
where k.system = 'ICD10'
union
select k.id, c.concept_id from klinsight_codes k
join concept c on c.vocabulary_id = k.system and c.concept_code like k.muster
where k.system in ('ATC','OPS','SNOMED')
union
select k.id, c.concept_id from klinsight_codes k
join concept c on c.vocabulary_id = 'LOINC' and c.concept_code = k.muster
where k.system = 'LOINC-Code'
union
select k.id, c.concept_id from klinsight_codes k
join concept c on c.concept_id = case when k.system = 'ID' then k.muster::int end
where k.system = 'ID'
union
select k.id, c.concept_id from klinsight_codes k
join concept c on c.vocabulary_id = 'LOINC' and c.concept_name ilike k.muster || '%'
where k.system = 'LOINC';

-- Kontrolle: Codes ohne Treffer im lokalen Vokabular (idealerweise leer)
-- csv: generator_codes_ohne_treffer
select k.* from klinsight_codes k
where not exists (select 1 from klinsight_treffer t where t.id = k.id)
order by k.id;

-- 2b: concepts füllen
drop table if exists concepts;
create temp table concepts (concept_id int);

insert into concepts(concept_id)
with treffer as (
  select distinct t.concept_id, k.system, k.thema
  from klinsight_treffer t join klinsight_codes k on k.id = t.id
),
ziele as (                 -- Codes und ihre Standard-Concepts (z. B. ICD-10-GM -> SNOMED)
  select concept_id, system, thema from treffer
  union
  select cr.concept_id_2, t.system, t.thema from treffer t
  join concept_relationship cr on cr.concept_id_1 = t.concept_id
   and cr.relationship_id = 'Maps to' and cr.invalid_reason is null
)
select concept_id from ziele where concept_id <> 0
union                      -- Nachfahren nur für ATC (-> Wirkstoffe), SNOMED-Zeilen und die Kohorten-Concepts
select ca.descendant_concept_id from ziele z
join concept_ancestor ca on ca.ancestor_concept_id = z.concept_id
where z.system in ('ATC', 'SNOMED') or z.thema = 'Kohorte KS';

-- Medikation einschränken: nur ATC sowie RxNorm / RxNorm Extension auf Ingredient-Ebene
delete from concepts x
using concept c
where c.concept_id = x.concept_id
  and c.domain_id = 'Drug'
  and not (c.vocabulary_id = 'ATC'
           or (c.vocabulary_id in ('RxNorm', 'RxNorm Extension') and c.concept_class_id = 'Ingredient'));

-- Verteilung prüfen: woher kommen die Concepts?
-- csv: generator_verteilung
select c.vocabulary_id, c.domain_id, count(*) as anzahl
from concepts x join concept c on c.concept_id = x.concept_id
group by c.vocabulary_id, c.domain_id
order by anzahl desc;

-- csv: generator_anzahl
select count(*) as anzahl_concepts from concepts;

-- Gegencheck: alle Concepts der Liste mit Name, Domäne, Vokabular und Herkunft
-- csv: generator_gegencheck
--   herkunft: Code = direkt aus der Code-Liste, Maps to = Standard-Ziel eines Codes,
--             Nachfahre = Unterbegriff (ATC -> Wirkstoff, SNOMED, Kohorte)
with herkunft as (
  select t.concept_id, k.thema, 'Code' as herkunft
  from klinsight_treffer t join klinsight_codes k on k.id = t.id
  union
  select cr.concept_id_2, k.thema, 'Maps to'
  from klinsight_treffer t join klinsight_codes k on k.id = t.id
  join concept_relationship cr on cr.concept_id_1 = t.concept_id
   and cr.relationship_id = 'Maps to' and cr.invalid_reason is null
  union
  select ca.descendant_concept_id, k.thema, 'Nachfahre'
  from klinsight_treffer t join klinsight_codes k on k.id = t.id
  join concept_ancestor ca on ca.ancestor_concept_id = t.concept_id
   and ca.descendant_concept_id <> t.concept_id
  where k.system in ('ATC', 'SNOMED') or k.thema = 'Kohorte KS'
)
select string_agg(distinct h.thema, '; ')     as thema,
       string_agg(distinct h.herkunft, '; ')  as herkunft,
       c.concept_id,
       c.concept_name,
       c.domain_id,
       c.vocabulary_id,
       c.concept_class_id,
       c.concept_code,
       case c.standard_concept when 'S' then 'Standard'
                               when 'C' then 'Classification'
                               else 'Non-standard' end as status
from concepts x
join concept c       on c.concept_id = x.concept_id
left join herkunft h on h.concept_id = x.concept_id
group by c.concept_id, c.concept_name, c.domain_id, c.vocabulary_id,
         c.concept_class_id, c.concept_code, c.standard_concept
order by thema nulls last, c.domain_id, c.vocabulary_id, c.concept_name;

-- Ausgabe: insert-Anweisung für general_concepts.sql
-- (build_concept_list.R schreibt sie nach output/diagnostics/concept_list/concepts_insert.sql.)
-- Lokale Concepts (ab 2 Mrd.) bleiben draußen: Sie sind standortspezifisch.
select 'insert into concepts(concept_id) values' || E'\n'
       || string_agg('(' || concept_id || ')', E',\n' order by concept_id)
       || E'\n;' as insert_anweisung
from concepts
where concept_id < 2000000000;

