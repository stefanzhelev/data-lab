-- Runs after the tables in tables/ are loaded (the dbt marts of dbt/models/eurostat-energy/, built from
-- the raw cache of the Eurostat API) and before the queries of the EU energy report (energy/eurostat/<section>/).
-- These views are the Evidence page's shared queries (bal_bal, ren_ren, ...): the raw data joined
-- to the EU-27 country list, with Eurostat codes turned into labels.

CREATE VIEW bal AS
SELECT b.year, b.nrg_bal, b.siec, b.value / 1000 AS mtoe, b.geo, c.country, c.member,
       CASE b.siec WHEN 'C0000X0350-0370' THEN 'Solid fossil fuels' WHEN 'P1000' THEN 'Solid fossil fuels'
            WHEN 'S2000' THEN 'Solid fossil fuels' WHEN 'G3000' THEN 'Natural gas' WHEN 'O4000XBIO' THEN 'Oil'
            WHEN 'N900H' THEN 'Nuclear' WHEN 'RA000' THEN 'Renewables and biofuels'
            WHEN 'W6100_6220' THEN 'Non-renewable waste' END AS fuel
FROM nrg_bal_s AS b JOIN countries AS c USING (geo);

CREATE VIEW ren AS
SELECT r.year, r.nrg_bal, r.value, r.geo, c.country, c.member,
       CASE r.nrg_bal WHEN 'REN' THEN 'Overall' WHEN 'REN_ELC' THEN 'Electricity'
            WHEN 'REN_HEAT_CL' THEN 'Heating and cooling' WHEN 'REN_TRA' THEN 'Transport' END AS sector
FROM nrg_ind_ren AS r JOIN countries AS c USING (geo);

CREATE VIEW eff AS
SELECT e.year, e.nrg_bal, e.value, e.geo, c.country, c.member
FROM nrg_ind_eff AS e JOIN countries AS c USING (geo);

CREATE VIEW ei AS
SELECT c.country, c.member, i.year, i.value
FROM nrg_ind_ei AS i JOIN countries AS c USING (geo);

CREATE VIEW imp AS
SELECT d.year, d.value, d.geo, c.country, c.member,
       CASE d.siec WHEN 'TOTAL' THEN 'All fuels' WHEN 'C0000X0350-0370' THEN 'Solid fossil fuels'
                   WHEN 'G3000' THEN 'Natural gas' WHEN 'O4000XBIO' THEN 'Oil' END AS fuel
FROM nrg_ind_id AS d JOIN countries AS c USING (geo);

CREATE VIEW gas AS
SELECT month, CASE nrg_bal WHEN 'IC_OBS' THEN 'Inland consumption' WHEN 'IPRD' THEN 'Production' WHEN 'IMP' THEN 'Imports' END AS flow,
       value / 1000 AS pj, geo
FROM nrg_cb_gasm;

-- Oil is folded into "Other" (the Evidence page shows it separately): with it the chart would
-- need nine colours, and the palette has eight.
CREATE VIEW elc AS
SELECT p.month, p.geo, c.country, p.value / 1000 AS twh,
       CASE p.siec WHEN 'C0000' THEN 'Coal' WHEN 'G3000' THEN 'Gas'
            WHEN 'N9000' THEN 'Nuclear' WHEN 'RA100' THEN 'Hydro' WHEN 'RA300' THEN 'Wind' WHEN 'RA400' THEN 'Solar'
            WHEN 'CF_R' THEN 'Bioenergy' WHEN 'TOTAL' THEN 'Total' ELSE 'Oil and other' END AS fuel
FROM nrg_cb_pem AS p JOIN countries AS c USING (geo)
WHERE p.month >= DATE '2017-01-01';

CREATE VIEW rw_cap AS
SELECT r.year, r.geo, c.country, c.member, r.value / 1000 AS gw,
       CASE r.siec WHEN 'RA100' THEN 'Hydro' WHEN 'RA200' THEN 'Geothermal' WHEN 'RA310' THEN 'Onshore wind'
                   WHEN 'RA320' THEN 'Offshore wind' WHEN 'RA420' THEN 'Solar PV' WHEN 'R5100' THEN 'Solid biofuels'
                   WHEN 'R5300' THEN 'Biogases' WHEN 'W6000' THEN 'Waste' END AS technology
FROM nrg_inf_epcrw AS r JOIN countries AS c USING (geo);

CREATE VIEW coal AS
SELECT s.year, s.geo, c.country, c.member, s.value / 1000 AS mt,
       CASE s.siec WHEN 'C0100' THEN 'Hard coal' ELSE 'Brown coal' END AS coal,
       CASE s.nrg_bal WHEN 'IPRD' THEN 'Production' WHEN 'IMP' THEN 'Imports' WHEN 'IC_CAL' THEN 'Inland consumption' END AS flow
FROM nrg_cb_sff AS s JOIN countries AS c USING (geo);

CREATE VIEW h2 AS
SELECT p.year, p.geo, c.country, c.member, p.value / 1000 AS pj,
       CASE p.nrg_tech WHEN 'NG' THEN 'Natural gas' WHEN 'OIL_PP' THEN 'Oil and petroleum products'
            WHEN 'SF' THEN 'Solid fossil fuels' WHEN 'REN' THEN 'Renewables (non-electric)'
            WHEN 'NRW' THEN 'Non-renewable waste' WHEN 'ELC_ELCYS' THEN 'Electrolysis'
            WHEN 'ELC_OTH' THEN 'Other electricity-based' WHEN 'OTH' THEN 'Other' END AS route
FROM nrg_ind_psth2 AS p JOIN countries AS c USING (geo);

CREATE VIEW fecf AS
SELECT f.year, f.geo, c.country, c.member, f.value AS share,
       CASE f.nrg_bal WHEN 'FC_E' THEN 'All sectors' WHEN 'FC_IND_E' THEN 'Industry' WHEN 'FC_TRA_E' THEN 'Transport'
                      WHEN 'FC_OTH_CP_E' THEN 'Services' WHEN 'FC_OTH_HH_E' THEN 'Households' END AS sector,
       CASE f.siec WHEN 'C0000X0350-0370' THEN 'Solid fossil fuels' WHEN 'G3000' THEN 'Natural gas'
                   WHEN 'O4000XBIO' THEN 'Oil' WHEN 'RA000' THEN 'Renewables and biofuels'
                   WHEN 'E7000' THEN 'Electricity' WHEN 'H8000' THEN 'Heat' WHEN 'X9900' THEN 'Other' END AS fuel
FROM nrg_ind_fecf AS f JOIN countries AS c USING (geo);

CREATE VIEW ep_hh AS
SELECT p.semester, p.date, p.tax, p.currency, p.value, p.geo, c.country, c.member
FROM nrg_pc_204 AS p JOIN countries AS c USING (geo);

CREATE VIEW gp_hh AS
SELECT p.semester, p.date, p.tax, p.currency, p.value, p.geo, c.country, c.member
FROM nrg_pc_202 AS p JOIN countries AS c USING (geo);

CREATE VIEW dd AS
SELECT d.year, d.indic_nrg, d.value, d.geo, c.country, c.member
FROM nrg_chdd_a AS d JOIN countries AS c USING (geo);
