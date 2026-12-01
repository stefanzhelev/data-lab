PIVOT (
    SELECT strftime(month, '%Y-%m') AS month, CASE siec WHEN 'C0100' THEN 'Hard coal' ELSE 'Brown coal' END AS coal,
           round(value / 1000, 2) AS mt
    FROM nrg_cb_sffm WHERE geo = 'EU27_2020'
) ON coal IN ('Hard coal', 'Brown coal') USING first(mt) ORDER BY month
