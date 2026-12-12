-- Cashless payments by instrument, one row per economy, year and instrument, with the comparative
-- tables' measures of each as columns: how many payments (in total, per inhabitant, as a share of all
-- cashless payments, growth) and their value (in USD, share, per payment, per inhabitant, in % of GDP,
-- real growth).
--
-- The instruments: credit transfers, direct debits, cheques, card and e-money payments and other
-- instruments, which add up to all cashless payments (level 'instrument'); the card and e-money
-- payments by kind of card, and e-money (level 'card'); and money remittances, a memo item. Where the
-- card and e-money total of a measure that adds up isn't published but its parts are, it is their sum
-- (is_derived): Japan publishes the total's value but not its number, and its kinds of card without
-- the number of credit card payments, so its "cards and e-money" count is debit cards and e-money,
-- the same total its shares of the number of payments add up to. Growth and the value per payment
-- are left as published. Shares of all cashless payments are as corrected in cpmi_calc_values, where the
-- BIS's total is below the sum of the instruments (is_corrected).
{%- set additive = ['number', 'number_per_inhabitant', 'number_share_pct', 'value_usd', 'value_share_pct',
                    'value_per_inhabitant_usd', 'value_pct_gdp'] %}
with v as (
    select v.country, v.year, s.instrument, s.measure, s.unit, v.value, v.is_corrected
    from {{ ref('cpmi_calc_values') }} as v
    join {{ ref('cpmi_calc_series') }} as s using (series_key)
    where s.indicator = 'M' and s.instrument <> 'A'
),
w as (
    select
        country,
        year,
        instrument,
        max(value) filter (where measure = 'N' and unit = 'N') as number,
        max(value) filter (where measure = 'N' and unit = 'Q') as number_per_inhabitant,
        max(value) filter (where measure = 'N' and unit = 'L') as number_share_pct,
        max(value) filter (where measure = 'N' and unit = 'G') as number_growth_pct,
        max(value) filter (where measure = 'V' and unit = 'A') as value_usd,
        max(value) filter (where measure = 'V' and unit = 'L') as value_share_pct,
        max(value) filter (where measure = 'V' and unit = 'S') as value_per_payment_usd,
        max(value) filter (where measure = 'V' and unit = 'Q') as value_per_inhabitant_usd,
        max(value) filter (where measure = 'V' and unit = 'I') as value_pct_gdp,
        max(value) filter (where measure = 'V' and unit = 'H') as value_real_growth_pct,
        false as is_derived,
        bool_or(is_corrected) as is_corrected
    from v
    group by all
),
-- the card and e-money total from its parts, for the measures that add up
parts as (
    select
        country,
        year,
        {%- for c in additive %}
        sum({{ c }}) as {{ c }}{{ ',' if not loop.last }}
        {%- endfor %}
    from w
    where instrument in ('F', 'G', 'H', 'I')
    group by all
),
cards as (
    select
        country,
        year,
        'E' as instrument,
        {%- for c in additive %}
        coalesce(e.{{ c }}, p.{{ c }}) as {{ c }},
        {%- endfor %}
        e.number_growth_pct,
        e.value_per_payment_usd,
        e.value_real_growth_pct,
        {%- for c in additive %}
        (e.{{ c }} is null and p.{{ c }} is not null){{ ' or' if not loop.last else ' as is_derived,' }}
        {%- endfor %}
        coalesce(e.is_corrected, false) as is_corrected
    from (select * from w where instrument = 'E') as e
    full join parts as p using (country, year)
),
names as (
    select *
    from (values
        ('B', 1, 'instrument', 'Credit transfers'),
        ('C', 2, 'instrument', 'Direct debits'),
        ('D', 3, 'instrument', 'Cheques'),
        ('E', 4, 'instrument', 'Cards and e-money'),
        ('J', 5, 'instrument', 'Other'),
        ('F', 6, 'card', 'Debit cards'),
        ('G', 7, 'card', 'Delayed debit cards'),
        ('H', 8, 'card', 'Credit cards'),
        ('I', 9, 'card', 'E-money'),
        ('K', 10, 'memo', 'Money remittances')
    ) as t(instrument, instrument_order, level, instrument_name)
),
all_rows as (
    select * from w where instrument <> 'E'
    union all by name
    select * from cards
)
select
    a.country,
    a.year,
    a.instrument,
    n.instrument_name,
    n.instrument_order,
    n.level,
    a.* exclude (country, year, instrument)
from all_rows as a
join names as n using (instrument)
