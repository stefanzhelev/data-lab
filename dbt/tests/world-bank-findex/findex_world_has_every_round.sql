-- The world aggregate has account ownership in every round, 2011 to 2024: the page's headline trend.
select wave
from (values (2011), (2014), (2017), (2021), (2024)) as t(wave)
anti join (
    select wave from {{ ref('findex_mart_indicators') }}
    where economy = 'WLD' and indicator = 'account_t_d'
) using (wave)
