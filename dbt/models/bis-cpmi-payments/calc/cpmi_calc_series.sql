-- The series of the comparative tables, one row each: an indicator, measure and unit by at most one
-- breakdown (payment instrument, cash withdrawal or deposit, terminal or card type). series_key strings
-- their codes together in the BIS's order, e.g. M.N.Q.B.Z.Z.Z, cashless payments, number, per inhabitant,
-- credit transfers. label names the series for charts ("Cashless payments: Credit transfers"), without
-- the measure and unit, which have columns of their own; a breakdown of "All" adds nothing to it (a
-- code of A doesn't always mean all: terminal A is "POS, all").
with s as (
    select distinct
        indicator, measure, unit, instrument, withdrawal, terminal, card,
        table_id, indicator_label, measure_label, unit_label, unit_mult,
        instrument_label, withdrawal_label, terminal_label, card_label
    from {{ ref('cpmi_src_comparative') }}
),
b as (
    select
        *,
        case
            when instrument <> 'Z' then 'instrument'
            when withdrawal <> 'Z' then 'withdrawal'
            when terminal <> 'Z' then 'terminal'
            when card <> 'Z' then 'card'
        end as breakdown,
        case
            when instrument <> 'Z' then instrument
            when withdrawal <> 'Z' then withdrawal
            when terminal <> 'Z' then terminal
            when card <> 'Z' then card
        end as breakdown_code,
        case
            when instrument <> 'Z' then instrument_label
            when withdrawal <> 'Z' then withdrawal_label
            when terminal <> 'Z' then terminal_label
            when card <> 'Z' then card_label
        end as breakdown_label
    from s
)
select
    concat_ws('.', indicator, measure, unit, instrument, withdrawal, terminal, card) as series_key,
    table_id,
    indicator,
    indicator_label,
    measure,
    measure_label,
    unit,
    unit_label,
    unit_mult,
    instrument,
    withdrawal,
    terminal,
    card,
    breakdown,
    breakdown_code,
    breakdown_label,
    case
        when breakdown_label is null or breakdown_label = 'All' then indicator_label
        -- "Cards, with a debit function" -> "Cards with a debit function"
        when breakdown = 'card' and card = 'A' then 'Cards'
        when breakdown = 'card' then 'Cards ' || replace(regexp_replace(card_label, '^Cards, ', ''), ',all', ', all')
        else indicator_label || ': ' || breakdown_label
    end as label
from b
