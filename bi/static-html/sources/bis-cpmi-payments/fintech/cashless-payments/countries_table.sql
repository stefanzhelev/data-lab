-- Section 7: every economy in the latest year with its headline measures; blank where it doesn't
-- publish one.
SELECT country_name AS economy,
       round(cashless_per_inhabitant) AS cashless_pc,
       round(fast_share_pct, 1) AS fast_share,
       round(card_share_pct, 1) AS card_share,
       round(credit_transfer_share_pct, 1) AS credit_transfer_share,
       round(cheque_share_pct, 2) AS cheque_share,
       round(cash_pct_gdp, 1) AS cash_gdp,
       round(cards_per_inhabitant, 1) AS cards_pc,
       round(atms_per_million) AS atms_pm,
       round(cash_withdrawals_per_inhabitant, 1) AS withdrawals_pc
FROM last_year
ORDER BY economy
