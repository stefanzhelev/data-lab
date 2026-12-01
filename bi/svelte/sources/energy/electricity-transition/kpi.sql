-- The four headline numbers: one row.
SELECT
    w.year,
    round(w.electricity_generation)                                               AS generation_twh,
    round(w.low_carbon_share_elec / 100, 4)                                       AS low_carbon_share,
    round((w.low_carbon_share_elec - w10.low_carbon_share_elec) / 100, 4)         AS low_carbon_change_10y,
    round((w.wind_electricity + w.solar_electricity) / w.electricity_generation, 4) AS wind_solar_share,
    round(w.carbon_intensity_elec)                                                AS carbon_intensity
FROM latest
JOIN owid_energy AS w   ON w.country = 'World'   AND w.year = latest.latest_year
JOIN owid_energy AS w10 ON w10.country = 'World' AND w10.year = latest.latest_year - 10
