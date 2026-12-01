-- EU net generation by fuel, TWh a month, since 2017.
PIVOT (
    SELECT strftime(month, '%Y-%m') AS month, fuel, round(sum(twh), 1) AS twh FROM elc
    WHERE geo = 'EU27_2020' AND fuel <> 'Total' GROUP BY ALL
) ON fuel IN ('Coal', 'Gas', 'Oil and other', 'Nuclear', 'Hydro', 'Wind', 'Solar', 'Bioenergy')
USING first(twh) ORDER BY month
