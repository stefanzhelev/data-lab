-- Month ends from the first timeline row to the last (plans run years past the snapshot).
-- is_planned marks month ends after the snapshot date.
with bounds as (
    select min(event_date) as first_date, max(event_date) as last_date
    from {{ ref('aidc_src_timelines') }}
)

select
    last_day(month_start)::date as month_end,
    last_day(month_start)::date > date '{{ var("aidc_snapshot") }}' as is_planned
from bounds, generate_series(date_trunc('month', first_date), date_trunc('month', last_date), interval 1 month) as g(month_start)
