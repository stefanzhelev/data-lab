-- Gross inland deliveries by product, thousand tonnes a month.
PIVOT (
    SELECT strftime(month, '%Y-%m') AS month,
           CASE siec WHEN 'O4652' THEN 'Motor gasoline' WHEN 'O4671' THEN 'Gas oil and diesel'
                     WHEN 'O4661' THEN 'Jet fuel (kerosene)' WHEN 'O4630' THEN 'LPG' WHEN 'O4680' THEN 'Fuel oil' END AS product,
           round(value) AS value
    FROM nrg_cb_oilm WHERE geo = 'EU27_2020'
) ON product IN ('Gas oil and diesel', 'Motor gasoline', 'Jet fuel (kerosene)', 'Fuel oil', 'LPG')
USING first(value) ORDER BY month
