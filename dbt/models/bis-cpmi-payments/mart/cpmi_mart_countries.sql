-- One row per economy and year: the headline measures of how it pays, side by side. Cash (banknotes and
-- coins in circulation) against cashless payments, fast payments, cards, terminals and cash withdrawals,
-- with population and GDP. Terminals per inhabitant are published as fractions; here they are per
-- million inhabitants. Card payments per inhabitant come from cpmi_calc_instruments (summed from the
-- kinds of card where the total isn't published). is_corrected: at least one of the year's values is
-- corrected in cpmi_calc_values (the cashless payments total below the sum of its instruments).
with v as (
    select country, series_key, year, value, is_corrected from {{ ref('cpmi_calc_values') }}
),
w as (
    select
        country,
        year,
        max(value) filter (where series_key = 'B.N.N.Z.Z.Z.Z') as population,
        max(value) filter (where series_key = 'A.V.A.Z.Z.Z.Z') as gdp_usd,
        max(value) filter (where series_key = 'C.V.B.Z.Z.Z.Z') as gdp_per_capita_usd,
        -- cash: banknotes and coins in circulation
        max(value) filter (where series_key = 'F.V.A.Z.Z.Z.Z') as cash_usd,
        max(value) filter (where series_key = 'F.V.I.Z.Z.Z.Z') as cash_pct_gdp,
        max(value) filter (where series_key = 'F.V.J.Z.Z.Z.Z') as cash_pct_m1,
        max(value) filter (where series_key = 'F.V.Q.Z.Z.Z.Z') as cash_per_inhabitant_usd,
        -- all cashless payments
        max(value) filter (where series_key = 'M.N.N.A.Z.Z.Z') as cashless_payments,
        max(value) filter (where series_key = 'M.N.Q.A.Z.Z.Z') as cashless_per_inhabitant,
        max(value) filter (where series_key = 'M.N.G.A.Z.Z.Z') as cashless_growth_pct,
        max(value) filter (where series_key = 'M.V.A.A.Z.Z.Z') as cashless_value_usd,
        max(value) filter (where series_key = 'M.V.I.A.Z.Z.Z') as cashless_value_pct_gdp,
        max(value) filter (where series_key = 'M.V.S.A.Z.Z.Z') as cashless_value_per_payment_usd,
        -- fast (instant) payments
        max(value) filter (where series_key = 'N.N.N.A.Z.Z.Z') as fast_payments,
        max(value) filter (where series_key = 'N.N.Q.A.Z.Z.Z') as fast_per_inhabitant,
        max(value) filter (where series_key = 'N.N.L.A.Z.Z.Z') as fast_share_pct,
        max(value) filter (where series_key = 'N.V.L.A.Z.Z.Z') as fast_value_share_pct,
        max(value) filter (where series_key = 'N.V.I.A.Z.Z.Z') as fast_value_pct_gdp,
        -- cards, terminals and cash withdrawals
        max(value) filter (where series_key = 'T.N.Q.Z.Z.Z.A') as cards_per_inhabitant,
        max(value) filter (where series_key = 'U.N.Q.Z.Z.A.Z') * 1e6 as pos_per_million,
        max(value) filter (where series_key = 'U.N.Q.Z.Z.D.Z') * 1e6 as atms_per_million,
        max(value) filter (where series_key = 'R.N.Q.Z.B.Z.Z') as cash_withdrawals_per_inhabitant,
        bool_or(is_corrected) as is_corrected
    from v
    group by all
),
i as (
    select
        country,
        year,
        max(number_per_inhabitant) filter (where instrument = 'E') as card_payments_per_inhabitant,
        max(number_share_pct) filter (where instrument = 'E') as card_share_pct,
        max(number_share_pct) filter (where instrument = 'B') as credit_transfer_share_pct,
        max(number_share_pct) filter (where instrument = 'D') as cheque_share_pct
    from {{ ref('cpmi_calc_instruments') }}
    group by all
)
select
    w.country,
    c.country_name,
    c.kind,
    c.in_euro_area,
    w.year,
    w.* exclude (country, year),
    i.* exclude (country, year),
    w.year = max(w.year) over (partition by w.country) as is_latest_year
from w
join {{ ref('cpmi_calc_countries') }} as c using (country)
left join i using (country, year)
