-- The three weekly releases (one week of conversations each), Claude.ai and 1P API, as published:
-- long format, ISO2 country codes, counts and percentages. Only adds which release and source a row is from.
{% set files = [
    ('2025-09-15', 'claude_ai', 'claude_ai_2025_09_15'),
    ('2025-09-15', '1p_api', 'api_2025_09_15'),
    ('2026-01-15', 'claude_ai', 'claude_ai_2026_01_15'),
    ('2026-01-15', '1p_api', 'api_2026_01_15'),
    ('2026-03-24', 'claude_ai', 'claude_ai_2026_03_24'),
    ('2026-03-24', '1p_api', 'api_2026_03_24'),
] %}

{% for release, source_id, table in files %}
select
    date '{{ release }}' as release,
    '{{ source_id }}' as source_id,
    platform_and_product as product,
    date_start,
    date_end,
    geo_id::varchar as geo_id,
    geography,
    facet,
    level::integer as level,
    variable,
    cluster_name::varchar as cluster_name,
    value::double as value
from {{ source('aei_raw', table) }}
{% if not loop.last %}union all{% endif %}
{% endfor %}
