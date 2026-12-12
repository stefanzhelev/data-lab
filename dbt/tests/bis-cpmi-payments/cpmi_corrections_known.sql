-- Reads two models: dagster-dbt attaches it, as an asset check, to the one meta names.
{{ config(meta={'dagster': {'ref': {'name': 'cpmi_calc_values'}}}) }}
-- The BIS's totals of cashless payments that cpmi_calc_values corrects (where the instruments add up to
-- more than the total) are the ones listed here, no more and no fewer. A new one fails the build until
-- it is looked at and added; one that is gone means the BIS fixed its total, so take it off the list
-- (and the page's note, bi/static-html/src/routes/fintech/cashless-payments/+page.svelte).
-- Each reported to the BIS (report drafted 2026-12-12):
--   FR 2020, number: 24.3bn payments published, 26.4bn the sum of its instruments (+8.9%)
--   GB 2014, value:  USD 9.91tn published, 11.31tn the sum of its instruments (+14.1%)
--   GB 2015, value:  USD 9.27tn published, 10.98tn the sum of its instruments (+18.4%)
with expected as (
    select * from (values
        ('FR', 2020, 'N'),
        ('GB', 2014, 'V'),
        ('GB', 2015, 'V')
    ) as t(country, year, measure)
),
corrected as (
    select v.country, v.year, s.measure
    from {{ ref('cpmi_calc_values') }} as v
    join {{ ref('cpmi_calc_series') }} as s using (series_key)
    where s.indicator = 'M' and s.instrument = 'A' and v.is_corrected
      and ((s.measure = 'N' and s.unit = 'N') or (s.measure = 'V' and s.unit = 'A'))
)
select
    country,
    year,
    measure,
    case when c.country is null then 'listed but no longer corrected' else 'corrected but not listed' end as problem
from expected as e
full join corrected as c using (country, year, measure)
where e.country is null or c.country is null
