-- Enterprises using at least one AI technology (E_AI_TANY) and using none (E_AI_TX) exclude each other,
-- so together they are at most 100%. They are often less: the rest didn't answer (in the EU in 2021,
-- 7.65% + 87.13% = 94.78%). A few unflagged Slovenian and Lithuanian sector or size rows go up to
-- 100.49% (the two shares are estimated separately), so 0.5 points are allowed.
select geo, year, size_emp, nace_r2,
       max(value) filter (where indic_is = 'E_AI_TANY') as users,
       max(value) filter (where indic_is = 'E_AI_TX') as non_users
from {{ ref('euai_calc_enterprises') }}
where unit = 'PC_ENT' and indic_is in ('E_AI_TANY', 'E_AI_TX')
group by all
having count(*) = 2 and users + non_users > 100.5
