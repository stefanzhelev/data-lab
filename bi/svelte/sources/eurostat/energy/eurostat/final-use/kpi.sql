SELECT max(year) AS year,
       round(arg_max(share, year) FILTER (WHERE sector = 'All sectors' AND fuel = 'Electricity') / 100, 4) AS electricity,
       round(arg_max(share, year) FILTER (WHERE sector = 'Transport' AND fuel = 'Oil') / 100, 4) AS transport_oil,
       round(arg_max(share, year) FILTER (WHERE sector = 'Households' AND fuel = 'Natural gas') / 100, 4) AS household_gas
FROM fecf WHERE geo = 'EU27_2020'
