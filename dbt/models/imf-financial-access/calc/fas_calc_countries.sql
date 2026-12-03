-- The countries in FAS, with the IMF's name and a short one for charts: the name before its first
-- comma ("Korea, Republic of" -> "Korea"), except where that would be ambiguous or unfamiliar.
with names as (
    select distinct
        o.country,
        c.label as imf_name
    from {{ ref('fas_src_observations') }} as o
    left join {{ ref('fas_src_codelists') }} as c
        on c.codelist = 'CL_COUNTRY' and c.code = o.country
)
select
    country,
    imf_name,
    case country
        when 'COD' then 'DR Congo'
        when 'COG' then 'Congo'
        when 'HKG' then 'Hong Kong SAR'
        when 'MAC' then 'Macao SAR'
        when 'NRU' then 'Nauru'
        else trim(split_part(imf_name, ',', 1))
    end as country_name
from names
