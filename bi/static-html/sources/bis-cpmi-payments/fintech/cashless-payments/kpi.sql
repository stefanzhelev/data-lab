-- The headline numbers, one row: the years covered, payments per person, fast payments, cash in
-- circulation and cheques in the countries the text names.
SELECT
    y.last_year,
    y.first_year,
    (SELECT count(*) FROM last_year WHERE kind = 'country' AND cashless_per_inhabitant IS NOT NULL) AS countries,
    (SELECT median(cashless_per_inhabitant) FROM last_year WHERE kind = 'country') AS median_pc,
    (SELECT median(cashless_per_inhabitant) FROM countries WHERE kind = 'country' AND year = y.first_year) AS median_pc_first,
    (SELECT arg_max(country_name, cashless_per_inhabitant) FROM last_year) AS top_pc_country,
    (SELECT max(cashless_per_inhabitant) FROM last_year) AS top_pc,
    val('IN', 'cashless_per_inhabitant', y.last_year) AS in_pc,
    val('IN', 'cashless_per_inhabitant', y.first_year) AS in_pc_first,
    val('BR', 'cashless_per_inhabitant', y.last_year) AS br_pc,
    val('BR', 'cashless_per_inhabitant', 2019) AS br_pc_2019,
    val('IN', 'fast_share_pct', y.last_year) AS in_fast,
    val('AR', 'fast_share_pct', y.last_year) AS ar_fast,
    val('BR', 'fast_share_pct', y.last_year) AS br_fast,
    val('MX', 'fast_share_pct', y.last_year) AS mx_fast,
    val('IN', 'card_share_pct', y.last_year) AS in_card,
    (SELECT count(*) FROM last_year WHERE fast_share_pct IS NOT NULL) AS fast_countries,
    (SELECT median(card_share_pct) FROM last_year WHERE kind = 'country') AS median_card,
    val('XM', 'cash_pct_gdp', y.last_year) AS xm_cash,
    val('XM', 'cash_pct_gdp', y.first_year) AS xm_cash_first,
    val('JP', 'cash_pct_gdp', y.last_year) AS jp_cash,
    val('US', 'cash_pct_gdp', y.last_year) AS us_cash,
    val('US', 'cash_pct_gdp', y.first_year) AS us_cash_first,
    val('SE', 'cash_pct_gdp', y.last_year) AS se_cash,
    val('SE', 'cash_pct_gdp', y.first_year) AS se_cash_first,
    -- economies whose cash in circulation, in % of GDP, is higher than in the first year
    (SELECT count(*) FILTER (WHERE l.cash_pct_gdp > f.cash_pct_gdp) FROM last_year AS l
        JOIN countries AS f ON f.country = l.country AND f.year = y.first_year) AS cash_up,
    (SELECT count(*) FROM last_year AS l
        JOIN countries AS f ON f.country = l.country AND f.year = y.first_year
        WHERE l.cash_pct_gdp IS NOT NULL AND f.cash_pct_gdp IS NOT NULL) AS cash_both,
    val('IN', 'cheque_share_pct', y.first_year) AS in_chq_first,
    val('IN', 'cheque_share_pct', y.last_year) AS in_chq,
    val('US', 'cheque_share_pct', y.first_year) AS us_chq_first,
    val('US', 'cheque_share_pct', y.last_year) AS us_chq,
    val('FR', 'cheque_share_pct', y.first_year) AS fr_chq_first,
    val('FR', 'cheque_share_pct', y.last_year) AS fr_chq,
    -- credit transfers' share of the value of cashless payments, the median country
    (SELECT median(value_share_pct) FROM mix_last_year WHERE instrument = 'B' AND kind = 'country') AS median_ct_value
FROM years AS y
