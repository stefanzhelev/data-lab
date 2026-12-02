-- The monthly release (calendar months), Claude.ai and 1P API, as published: ISO3 country codes,
-- category hierarchy, rounded percentages and means. Only adds which release and source a row is from.
{% set files = [
    ('2026-06-26', 'claude_ai', 'claude_ai_2026_06_26'),
    ('2026-06-26', '1p_api', 'api_2026_06_26'),
] %}

{% for release, source_id, table in files %}
select
    date '{{ release }}' as release,
    '{{ source_id }}' as source_id,
    date_start,
    date_end,
    geo_id::varchar as geo_id,
    geo_level,
    category_name,
    hierarchy_level::integer as hierarchy_level,
    metric_id,
    value::double as value,
    node_name::varchar as node_name,
    node_external_id::varchar as node_external_id
from {{ source('aei_raw', table) }}
{% if not loop.last %}union all{% endif %}
{% endfor %}
