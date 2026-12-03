-- Section 9: every country surveyed in the latest round: its region, income group and headline shares,
-- in percent; blank where it wasn't asked (high-income economies had a shorter questionnaire).
SELECT economy_name AS country,
       any_value(region) AS region,
       any_value(income_group) AS income_group,
       round(max(100 * value) FILTER (WHERE indicator = 'account_t_d'), 1) AS account,
       round(max(100 * value) FILTER (WHERE indicator = 'fiaccount_t_d'), 1) AS fi_account,
       round(max(100 * value) FILTER (WHERE indicator = 'mobileaccount_t_d'), 1) AS mobile_money,
       round(max(100 * value) FILTER (WHERE indicator = 'g20_any'), 1) AS digital_payment,
       round(max(100 * value) FILTER (WHERE indicator = 'fin17a_17a1_d'), 1) AS saved_account,
       round(max(100 * value) FILTER (WHERE indicator = 'fin22a_22a1_22g_d'), 1) AS borrowed_formal,
       round(max(100 * value) FILTER (WHERE indicator = 'con1'), 1) AS phone,
       round(max(100 * value) FILTER (WHERE indicator = 'internet'), 1) AS internet
FROM last_round
GROUP BY economy_name
ORDER BY country
