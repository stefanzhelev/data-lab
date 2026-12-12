-- The comparative tables' values, one row per economy, series and year: as published
-- (value_published, in units of 10^unit_mult), in plain units (value_uncorrected: USD, a number of
-- payments, cards or terminals, persons), and corrected (value). Ratios (per inhabitant, % of GDP,
-- shares, growth) have unit_mult 0 and are the same in the first two.
--
-- The correction: all cashless payments are the sum of the five instruments (credit transfers, direct
-- debits, cheques, card and e-money payments, other), and where a country publishes only some of them
-- the total can be more than their sum, never less. Where the instruments the BIS publishes add up to
-- more than its total, by over 1% (France's number of payments in 2020: 26.4bn against 24.3bn; the
-- United Kingdom's value in 2014 and 2015: USD 11.3tn against 9.9tn, and 11.0tn against 9.3tn), the
-- total is too low: here it is their sum, and every series computed from it is scaled to match: the
-- total per inhabitant, per day and in % of GDP, every share of all cashless payments (instruments' and
-- fast payments'), the value per payment, and the total's growth in that year and the next.
-- is_corrected marks them; tests/bis-cpmi-payments/cpmi_corrections_known.sql lists the corrections
-- expected, so a new one, or the BIS fixing one, fails the build until it is looked at.
with published as (
    select
        v.country,
        concat_ws('.', v.indicator, v.measure, v.unit, v.instrument, v.withdrawal, v.terminal, v.card) as series_key,
        v.indicator,
        v.measure,
        v.unit,
        v.instrument,
        v.year,
        v.value as value_published,
        v.unit_mult,
        v.value * pow(10, v.unit_mult) as value_uncorrected
    from {{ ref('cpmi_src_comparative') }} as v
),
-- all cashless payments against the sum of the instruments, by number (in units) and value (in USD)
totals as (
    select
        country,
        year,
        measure,
        max(value_uncorrected) filter (where instrument = 'A') as total,
        sum(value_uncorrected) filter (where instrument in ('B', 'C', 'D', 'E', 'J')) as instruments_total
    from published
    where indicator = 'M' and ((measure = 'N' and unit = 'N') or (measure = 'V' and unit = 'A'))
    group by all
),
-- the factor each measure's total is scaled by: the instruments' sum over the published total
factors as (
    select
        country,
        year,
        coalesce(max(instruments_total / total) filter (where measure = 'N'), 1) as factor_number,
        coalesce(max(instruments_total / total) filter (where measure = 'V'), 1) as factor_value
    from totals
    where instruments_total > total * 1.01
    group by all
),
scaled as (
    select
        p.*,
        coalesce(case p.measure when 'N' then f.factor_number else f.factor_value end, 1) as factor,
        coalesce(case p.measure when 'N' then fp.factor_number else fp.factor_value end, 1) as factor_prev,
        coalesce(f.factor_value, 1) / coalesce(f.factor_number, 1) as factor_per_payment
    from published as p
    left join factors as f on f.country = p.country and f.year = p.year
    left join factors as fp on fp.country = p.country and fp.year = p.year - 1
),
rules as (
    select
        *,
        case
            -- the total, per inhabitant, per million, per day, in % of GDP: in proportion to it
            when indicator = 'M' and instrument = 'A' and unit in ('N', 'A', 'B', 'Q', 'R', 'T', 'I') then 'total'
            -- shares of all cashless payments: over it
            when indicator in ('M', 'N') and unit = 'L' then 'share'
            -- the total's growth on the year before, each year's total corrected
            when indicator = 'M' and instrument = 'A' and unit in ('G', 'H') then 'growth'
            -- the value per payment: the value total over the number total
            when indicator = 'M' and instrument = 'A' and unit = 'S' then 'per_payment'
        end as rule
    from scaled
),
flagged as (
    select
        *,
        case rule
            when 'growth' then factor <> 1 or factor_prev <> 1
            when 'per_payment' then factor_per_payment <> 1
            else rule is not null and factor <> 1
        end as is_corrected
    from rules
)
select
    country,
    series_key,
    year,
    value_published,
    unit_mult,
    value_uncorrected,
    case
        when not is_corrected then value_uncorrected
        when rule = 'total' then value_uncorrected * factor
        when rule = 'share' then value_uncorrected / factor
        when rule = 'growth' then ((1 + value_uncorrected / 100) * factor / factor_prev - 1) * 100
        when rule = 'per_payment' then value_uncorrected * factor_per_payment
    end as value,
    is_corrected
from flagged
