-- Household final energy consumption by end use, PJ, since 2015.
PIVOT (
    SELECT year, CASE nrg_bal WHEN 'FC_OTH_HH_E_SH' THEN 'Space heating' WHEN 'FC_OTH_HH_E_SC' THEN 'Space cooling'
                              WHEN 'FC_OTH_HH_E_WH' THEN 'Water heating' WHEN 'FC_OTH_HH_E_CK' THEN 'Cooking'
                              WHEN 'FC_OTH_HH_E_LE' THEN 'Lighting and appliances' WHEN 'FC_OTH_HH_E_OE' THEN 'Other' END AS end_use,
           round(value / 1000) AS pj
    FROM nrg_d_hhq
    WHERE geo = 'EU27_2020' AND siec = 'TOTAL' AND nrg_bal <> 'FC_OTH_HH_E' AND year >= 2015
) ON end_use IN ('Space heating', 'Water heating', 'Lighting and appliances', 'Cooking', 'Space cooling', 'Other')
USING first(pj) ORDER BY year
