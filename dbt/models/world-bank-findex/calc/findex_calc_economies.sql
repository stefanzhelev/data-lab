-- The economies in Findex: the countries (and territories) with the World Bank's name, a short one for
-- charts, their region and income group, and the aggregates the World Bank publishes (the world,
-- developing economies, the six developing regions and the four income groups). The regions exclude
-- high-income economies, which are a region of their own, "High income", as in the World Bank's
-- tables; the short region names drop "(excluding high income)".
with e as (
    select
        economy,
        any_value(economy_name) as economy_name,
        any_value(region) as region,
        any_value(income_group) as income_group,
        arg_max(adult_population, survey_year) filter (where adult_population is not null) as adult_population
    from {{ ref('findex_src_observations') }}
    group by economy
)
select
    economy,
    economy_name as findex_name,
    case
        when economy = 'WLD' then 'World'
        when economy = 'COD' then 'DR Congo'
        when economy = 'COG' then 'Congo'
        when economy = 'HKG' then 'Hong Kong SAR'
        when economy = 'RUS' then 'Russia'
        when economy = 'SYR' then 'Syria'
        when economy = 'LAO' then 'Laos'
        when economy = 'KGZ' then 'Kyrgyzstan'
        when economy = 'SVK' then 'Slovakia'
        when economy = 'TUR' then 'Türkiye'
        when economy = 'CIV' then 'Côte d''Ivoire'
        when economy = 'LMY' then 'Developing economies'
        when region is null then replace(economy_name, ' (excluding high income)', '')
        else trim(split_part(economy_name, ',', 1))
    end as economy_short,
    case
        when economy = 'WLD' then 'world'
        when economy = 'LMY' then 'developing'
        when economy in ('HIC', 'UMC', 'LMC', 'LIC') then 'income group'
        when region is null then 'region'
        else 'country'
    end as kind,
    replace(region, ' (excluding high income)', '') as region,
    income_group,
    adult_population
from e
