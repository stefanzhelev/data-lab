-- split: currency
-- Household prices by country, latest half-year, all taxes, in EUR and in PPS.
SELECT currency, country, round(value, 4) AS value FROM ep_hh
WHERE (member OR geo = 'EU27_2020') AND tax = 'I_TAX'
  AND date = (SELECT max(date) FROM ep_hh WHERE geo = 'EU27_2020')
ORDER BY currency, value DESC, country
