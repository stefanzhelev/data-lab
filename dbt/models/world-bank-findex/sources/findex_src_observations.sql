-- The Global Findex Database as published, long and typed: one row per economy, survey year,
-- population group and indicator with a value (a share of adults, 0 to 1). The CSV has one column per
-- indicator (~430); unpivoted, "NA" (no value: a question not asked there, or that year) is dropped.
with unpivoted as (
    unpivot {{ source('findex_raw', 'findex') }}
    on columns(* exclude (countrynewwb, codewb, "year", pop_adult, regionwb24_hi, incomegroupwb24, "group", group2))
    into name indicator value raw_value
)
select
    codewb as economy,
    countrynewwb as economy_name,
    nullif(regionwb24_hi, 'NA') as region,
    nullif(incomegroupwb24, 'NA') as income_group,
    "year"::integer as survey_year,
    "group" as split,
    group2 as population_group,
    try_cast(nullif(pop_adult, 'NA') as bigint) as adult_population,
    indicator,
    raw_value::double as value
from unpivoted
where raw_value <> 'NA'
