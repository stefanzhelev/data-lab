select geo, year, indic_is, unit, size_emp, nace_r2, count(*) as n
from {{ ref('euai_calc_enterprises') }}
group by all
having count(*) > 1
