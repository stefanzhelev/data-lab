-- The published values of every indicator in the glossary: one row per economy, survey round,
-- population group and indicator. Findex is a survey run in rounds (2011, 2014, 2017, 2021, 2024);
-- covid delayed the 2021 round to 2022 in 16 countries, so `wave` names the round and `survey_year` the
-- year of the fieldwork. Values are shares of the adults (15+) in the group, 0 to 1.
select
    o.economy,
    case when o.survey_year = 2022 then 2021 else o.survey_year end as wave,
    o.survey_year,
    o.split,
    o.population_group,
    o.indicator,
    o.value
from {{ ref('findex_src_observations') }} as o
semi join {{ ref('findex_src_glossary') }} as g using (indicator)
