-- One row per site and AI lab using it, split from the tagged list ("OpenAI #likely, Microsoft #confident").
with users as (
    select data_center, trim(unnest(string_split(users_tagged, ','))) as user_tagged
    from {{ ref('aidc_src_data_centers') }}
    where users_tagged is not null
)

select
    data_center,
    {{ aidc_untagged('user_tagged') }} as user_name,
    {{ aidc_tag('user_tagged') }} as user_confidence
from users
