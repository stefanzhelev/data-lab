-- Cashless payments by instrument (cpmi_calc_instruments), one row per economy, year and instrument,
-- with the economy's name and kind: how many payments and of what value, in total, per inhabitant, as
-- shares of all cashless payments and per payment.
select
    i.country,
    c.country_name,
    c.kind,
    i.* exclude (country)
from {{ ref('cpmi_calc_instruments') }} as i
join {{ ref('cpmi_calc_countries') }} as c using (country)
