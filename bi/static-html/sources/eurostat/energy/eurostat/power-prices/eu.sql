-- EU average price by half-year, EUR per kWh: households with all taxes, businesses excluding VAT.
PIVOT (
    SELECT semester, 'Households, all taxes' AS consumer, round(value, 4) AS value FROM ep_hh
    WHERE geo = 'EU27_2020' AND tax = 'I_TAX' AND currency = 'EUR'
    UNION ALL
    SELECT semester, 'Non-households, excl. VAT', round(value, 4) FROM nrg_pc_205 WHERE geo = 'EU27_2020'
) ON consumer IN ('Households, all taxes', 'Non-households, excl. VAT') USING first(value) ORDER BY semester
