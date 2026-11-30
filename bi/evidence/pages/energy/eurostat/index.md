---
title: EU energy report
---

<script>
	import PageMeta from '$lib/PageMeta.svelte';
	import AspectRatio from '$lib/AspectRatio.svelte';
</script>

<PageMeta/>

The EU's energy system in fourteen sections, from where energy comes from to what it costs, built on
[Eurostat's energy database](https://ec.europa.eu/eurostat/web/energy/database). Figures are for the EU-27
unless a chart says otherwise; the latest year differs between datasets. The data is read from the Eurostat API
when the sources are refreshed, and every section ends with the full list of Eurostat datasets in its group.

## Balances

The EU still runs mostly on fossil fuels: oil, gas and coal supply about two thirds of its energy. Coal use has fallen by more than two thirds since 1990, while renewables have almost quadrupled.

Data: [`nrg_bal_s`](https://ec.europa.eu/eurostat/databrowser/view/nrg_bal_s/default/table?lang=en), [`nrg_ind_ffgae`](https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_ffgae/default/table?lang=en).

```sql bal_bal
SELECT b.year, b.nrg_bal, b.siec, b.value / 1000 AS mtoe, b.geo, c.country, c.member,
       CASE b.siec WHEN 'C0000X0350-0370' THEN 'Solid fossil fuels' WHEN 'P1000' THEN 'Solid fossil fuels'
            WHEN 'S2000' THEN 'Solid fossil fuels' WHEN 'G3000' THEN 'Natural gas' WHEN 'O4000XBIO' THEN 'Oil'
            WHEN 'N900H' THEN 'Nuclear' WHEN 'RA000' THEN 'Renewables and biofuels'
            WHEN 'W6100_6220' THEN 'Non-renewable waste' END AS fuel
FROM eurostat.nrg_bal_s AS b JOIN eurostat.countries AS c USING (geo)
```

```sql bal_kpi
SELECT max(b.year) AS year,
       arg_max(b.mtoe, b.year) FILTER (WHERE b.siec = 'TOTAL' AND b.nrg_bal = 'GAE') AS gae,
       arg_max(b.mtoe, b.year) FILTER (WHERE b.siec = 'TOTAL' AND b.nrg_bal = 'FC_E') AS fec,
       (arg_max(b.mtoe, b.year) FILTER (WHERE b.siec = 'RA000' AND b.nrg_bal = 'GAE'))
         / (arg_max(b.mtoe, b.year) FILTER (WHERE b.siec = 'TOTAL' AND b.nrg_bal = 'GAE')) AS renewable_share,
       (SELECT arg_max(value, year) / 100 FROM eurostat.nrg_ind_ffgae WHERE geo = 'EU27_2020') AS fossil_share
FROM ${bal_bal} AS b WHERE b.geo = 'EU27_2020'
```

<BigValue data={bal_kpi} value=gae title="EU gross available energy, {bal_kpi[0].year}" fmt='#,##0" Mtoe"'/>
<BigValue data={bal_kpi} value=fec title="Final energy consumption" fmt='#,##0" Mtoe"'/>
<BigValue data={bal_kpi} value=fossil_share title="Fossil share of supply" fmt=pct1/>
<BigValue data={bal_kpi} value=renewable_share title="Renewable share of supply" fmt=pct1/>

#### Supply by fuel

Gross available energy (production, net imports and stock changes), Mtoe.

```sql bal_supply
SELECT year, fuel, sum(mtoe) AS mtoe FROM ${bal_bal}
WHERE geo = 'EU27_2020' AND nrg_bal = 'GAE' AND fuel IS NOT NULL
GROUP BY ALL ORDER BY year, fuel
```

<AspectRatio let:height>
<AreaChart data={bal_supply} x=year y=mtoe series=fuel type=stacked xFmt='0' yFmt='#,##0' yAxisTitle="Mtoe" chartAreaHeight={height}/>
</AspectRatio>

#### Use by sector

Final energy consumption, Mtoe. Industry uses about a third less than in 1990; transport and services use more.

```sql bal_sectors
SELECT year, CASE nrg_bal WHEN 'FC_IND_E' THEN 'Industry' WHEN 'FC_TRA_E' THEN 'Transport'
                          WHEN 'FC_OTH_HH_E' THEN 'Households' WHEN 'FC_OTH_CP_E' THEN 'Services'
                          WHEN 'FC_OTH_AF_E' THEN 'Agriculture and forestry' END AS sector,
       mtoe
FROM ${bal_bal}
WHERE geo = 'EU27_2020' AND siec = 'TOTAL' AND nrg_bal IN ('FC_IND_E', 'FC_TRA_E', 'FC_OTH_HH_E', 'FC_OTH_CP_E', 'FC_OTH_AF_E')
ORDER BY year, sector
```

<AspectRatio let:height>
<LineChart data={bal_sectors} x=year y=mtoe series=sector xFmt='0' yFmt='#,##0' yAxisTitle="Mtoe" chartAreaHeight={height}/>
</AspectRatio>

#### Supply mix by country

Share of each fuel in gross available energy, %.

```sql bal_country_list
SELECT DISTINCT country FROM ${bal_bal} ORDER BY country
```

<Dropdown data={bal_country_list} name=bal_country value=country title="Country" defaultValue="Poland"/>

```sql bal_mix
WITH f AS (
    SELECT year, fuel, sum(mtoe) AS mtoe FROM ${bal_bal}
    WHERE country = '${inputs.bal_country.value}' AND nrg_bal = 'GAE' AND fuel IS NOT NULL
    GROUP BY ALL
)
SELECT year, fuel, 100 * mtoe / sum(mtoe) OVER (PARTITION BY year) AS share FROM f ORDER BY year, fuel
```

<AspectRatio let:height>
<AreaChart data={bal_mix} x=year y=share series=fuel type=stacked xFmt='0' yFmt='0.0' yMax=100 yAxisTitle="Share of gross available energy (%)" title={inputs.bal_country.value} chartAreaHeight={height}/>
</AspectRatio>

#### Fossil share by country

Fossil fuels as a share of gross available energy, latest year, %.

```sql bal_fossil
SELECT c.country, f.value FROM eurostat.nrg_ind_ffgae AS f JOIN eurostat.countries AS c USING (geo)
WHERE c.member AND f.year = (SELECT max(year) FROM eurostat.nrg_ind_ffgae WHERE geo = 'EU27_2020')
ORDER BY f.value DESC
```

<BarChart data={bal_fossil} x=country y=value swapXY=true sort=false yFmt='0.0' yAxisTitle="Fossil fuels, share of gross available energy (%)"/>

#### Datasets

All Eurostat datasets in this group, with links to the Eurostat data browser.

```sql bal_datasets
SELECT code, title, data_start || '–' || data_end AS coverage, last_update, url
FROM eurostat.catalog WHERE page = 'energy-balances' ORDER BY line
```

<DataTable data={bal_datasets} rows=all>
	<Column id=code/>
	<Column id=title wrap=true/>
	<Column id=coverage/>
	<Column id=last_update title="Last update"/>
	<Column id=url contentType=link linkLabel="Eurostat ↗" openInNewTab=true title=" "/>
</DataTable>

## Renewable share

A quarter of the energy the EU consumes now comes from renewable sources, against a 2030 target of 42.5%. Electricity is close to half renewable; transport is only about a tenth.

Data: [`nrg_ind_ren`](https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_ren/default/table?lang=en).

```sql ren_ren
SELECT r.year, r.nrg_bal, r.value, r.geo, c.country, c.member,
       CASE r.nrg_bal WHEN 'REN' THEN 'Overall' WHEN 'REN_ELC' THEN 'Electricity'
            WHEN 'REN_HEAT_CL' THEN 'Heating and cooling' WHEN 'REN_TRA' THEN 'Transport' END AS sector
FROM eurostat.nrg_ind_ren AS r JOIN eurostat.countries AS c USING (geo)
```

```sql ren_kpi
SELECT max(year) AS year,
       arg_max(value, year) FILTER (WHERE nrg_bal = 'REN') / 100     AS overall,
       arg_max(value, year) FILTER (WHERE nrg_bal = 'REN_ELC') / 100 AS electricity,
       arg_max(value, year) FILTER (WHERE nrg_bal = 'REN_HEAT_CL') / 100 AS heating,
       arg_max(value, year) FILTER (WHERE nrg_bal = 'REN_TRA') / 100 AS transport
FROM ${ren_ren} WHERE geo = 'EU27_2020'
```

<BigValue data={ren_kpi} value=overall title="EU renewable share, {ren_kpi[0].year}" fmt=pct1/>
<BigValue data={ren_kpi} value=electricity title="Electricity" fmt=pct1/>
<BigValue data={ren_kpi} value=heating title="Heating and cooling" fmt=pct1/>
<BigValue data={ren_kpi} value=transport title="Transport" fmt=pct1/>

#### By sector

Renewable share of gross final energy consumption, %. The line marks the 2030 target for the overall share.

```sql ren_eu
SELECT year, sector, value FROM ${ren_ren} WHERE geo = 'EU27_2020' ORDER BY year, sector
```

<AspectRatio let:height>
<LineChart data={ren_eu} x=year y=value series=sector xFmt='0' yFmt='0.0' yAxisTitle="Share (%)" chartAreaHeight={height}>
	<ReferenceLine y=42.5 label="2030 target (overall)"/>
</LineChart>
</AspectRatio>

#### By country

Overall renewable share, latest year, %.

```sql ren_latest
SELECT country, value FROM ${ren_ren}
WHERE member AND nrg_bal = 'REN' AND year = (SELECT max(year) FROM ${ren_ren} WHERE nrg_bal = 'REN' AND member)
ORDER BY value DESC
```

<BarChart data={ren_latest} x=country y=value swapXY=true sort=false yFmt='0.0' yAxisTitle="Overall renewable share (%)"/>

#### Sectors by country

Renewable share by sector, %.

```sql ren_country_list
SELECT DISTINCT country FROM ${ren_ren} WHERE member ORDER BY country
```

<Dropdown data={ren_country_list} name=ren_country value=country title="Country" defaultValue="Sweden"/>

```sql ren_compare
SELECT year, sector, value FROM ${ren_ren} WHERE country = '${inputs.ren_country.value}' ORDER BY year, sector
```

<AspectRatio let:height>
<LineChart data={ren_compare} x=year y=value series=sector xFmt='0' yFmt='0.0' yAxisTitle="Share (%)" title={inputs.ren_country.value} chartAreaHeight={height}/>
</AspectRatio>

#### Datasets

All Eurostat datasets in this group, with links to the Eurostat data browser.

```sql ren_datasets
SELECT code, title, data_start || '–' || data_end AS coverage, last_update, url
FROM eurostat.catalog WHERE page = 'renewable-energy-share' ORDER BY line
```

<DataTable data={ren_datasets} rows=all>
	<Column id=code/>
	<Column id=title wrap=true/>
	<Column id=coverage/>
	<Column id=last_update title="Last update"/>
	<Column id=url contentType=link linkLabel="Eurostat ↗" openInNewTab=true title=" "/>
</DataTable>

## Efficiency

EU energy consumption is falling, but not yet fast enough: primary consumption is about 200 Mtoe, and final consumption about 140 Mtoe, above the 2030 targets.

Data: [`nrg_ind_eff`](https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_eff/default/table?lang=en), [`nrg_ind_ei`](https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_ei/default/table?lang=en).

```sql eff_eff
SELECT e.year, e.nrg_bal, e.value, e.geo, c.country, c.member
FROM eurostat.nrg_ind_eff AS e JOIN eurostat.countries AS c USING (geo)
```

```sql eff_kpi
SELECT max(year) AS year,
       arg_max(value, year) FILTER (WHERE nrg_bal = 'PEC_EED') AS pec,
       arg_max(value, year) FILTER (WHERE nrg_bal = 'FEC_EED') AS fec,
       arg_max(value, year) FILTER (WHERE nrg_bal = 'PEC_DT2030') AS pec_gap,
       arg_max(value, year) FILTER (WHERE nrg_bal = 'FEC_DT2030') AS fec_gap,
       arg_max(value, year) FILTER (WHERE nrg_bal = 'PEC_EED') - arg_max(value, year) FILTER (WHERE nrg_bal = 'PEC_DT2030') AS pec_target,
       arg_max(value, year) FILTER (WHERE nrg_bal = 'FEC_EED') - arg_max(value, year) FILTER (WHERE nrg_bal = 'FEC_DT2030') AS fec_target
FROM ${eff_eff} WHERE geo = 'EU27_2020'
```

<BigValue data={eff_kpi} value=pec title="EU primary energy, {eff_kpi[0].year}" fmt='#,##0" Mtoe"'/>
<BigValue data={eff_kpi} value=pec_gap title="Above the 2030 target" fmt='#,##0" Mtoe"'/>
<BigValue data={eff_kpi} value=fec title="Final energy" fmt='#,##0" Mtoe"'/>
<BigValue data={eff_kpi} value=fec_gap title="Above the 2030 target" fmt='#,##0" Mtoe"'/>

#### Against the 2030 targets

Primary and final energy consumption as defined by the Energy Efficiency Directive, Mtoe. Dashed lines mark the 2030 targets.

```sql eff_eu
SELECT year, CASE nrg_bal WHEN 'PEC_EED' THEN 'Primary energy consumption' ELSE 'Final energy consumption' END AS measure, value
FROM ${eff_eff} WHERE geo = 'EU27_2020' AND nrg_bal IN ('PEC_EED', 'FEC_EED') ORDER BY year, measure
```

<AspectRatio let:height>
<LineChart data={eff_eu} x=year y=value series=measure xFmt='0' yFmt='#,##0' yAxisTitle="Mtoe" yMin=0 chartAreaHeight={height}>
	<ReferenceLine y={eff_kpi[0].pec_target} label="Primary target 2030" lineType=dashed/>
	<ReferenceLine y={eff_kpi[0].fec_target} label="Final target 2030" lineType=dashed/>
</LineChart>
</AspectRatio>

#### Intensity by country

Gross available energy per 1,000 PPS of GDP, latest year. Lower means more output per unit of energy.

```sql eff_ei
SELECT c.country, c.member, i.year, i.value
FROM eurostat.nrg_ind_ei AS i JOIN eurostat.countries AS c USING (geo)
```

```sql eff_ei_latest
SELECT country, value FROM ${eff_ei}
WHERE (member OR country = 'EU-27') AND year = (SELECT max(year) FROM ${eff_ei} WHERE country = 'EU-27')
ORDER BY value DESC
```

<BarChart data={eff_ei_latest} x=country y=value swapXY=true sort=false yFmt='0' yAxisTitle="kgoe per 1,000 PPS of GDP"/>

#### Intensity over time

Energy intensity against the EU, kgoe per 1,000 PPS of GDP.

```sql eff_country_list
SELECT DISTINCT country FROM ${eff_ei} WHERE member ORDER BY country
```

<Dropdown data={eff_country_list} name=eff_country value=country title="Country" defaultValue="Bulgaria"/>

```sql eff_ei_compare
SELECT year, country, value FROM ${eff_ei} WHERE country IN ('EU-27', '${inputs.eff_country.value}') ORDER BY year, country
```

<AspectRatio let:height>
<LineChart data={eff_ei_compare} x=year y=value series=country xFmt='0' yFmt='0' yAxisTitle="kgoe per 1,000 PPS of GDP" chartAreaHeight={height}/>
</AspectRatio>

#### Datasets

All Eurostat datasets in this group, with links to the Eurostat data browser.

```sql eff_datasets
SELECT code, title, data_start || '–' || data_end AS coverage, last_update, url
FROM eurostat.catalog WHERE page = 'energy-efficiency' ORDER BY line
```

<DataTable data={eff_datasets} rows=all>
	<Column id=code/>
	<Column id=title wrap=true/>
	<Column id=coverage/>
	<Column id=last_update title="Last update"/>
	<Column id=url contentType=link linkLabel="Eurostat ↗" openInNewTab=true title=" "/>
</DataTable>

## Imports

The EU imports well over half of its energy, including almost all of its oil and about 85% of its gas.

Data: [`nrg_ind_id`](https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_id/default/table?lang=en), [`nrg_ind_idooil`](https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_idooil/default/table?lang=en).

```sql imp_dep
SELECT d.year, d.value, d.geo, c.country, c.member,
       CASE d.siec WHEN 'TOTAL' THEN 'All fuels' WHEN 'C0000X0350-0370' THEN 'Solid fossil fuels'
                   WHEN 'G3000' THEN 'Natural gas' WHEN 'O4000XBIO' THEN 'Oil' END AS fuel
FROM eurostat.nrg_ind_id AS d JOIN eurostat.countries AS c USING (geo)
```

```sql imp_kpi
SELECT max(year) AS year,
       arg_max(value, year) FILTER (WHERE fuel = 'All fuels') / 100 AS total,
       arg_max(value, year) FILTER (WHERE fuel = 'Oil') / 100 AS oil,
       arg_max(value, year) FILTER (WHERE fuel = 'Natural gas') / 100 AS gas,
       arg_max(value, year) FILTER (WHERE fuel = 'Solid fossil fuels') / 100 AS coal
FROM ${imp_dep} WHERE geo = 'EU27_2020'
```

<BigValue data={imp_kpi} value=total title="EU import dependency, {imp_kpi[0].year}" fmt=pct1/>
<BigValue data={imp_kpi} value=oil title="Oil" fmt=pct1/>
<BigValue data={imp_kpi} value=gas title="Natural gas" fmt=pct1/>
<BigValue data={imp_kpi} value=coal title="Solid fossil fuels" fmt=pct1/>

#### By fuel

Net imports as a share of gross available energy, %. Values above 100% mean imports also went into stocks.

```sql imp_eu
SELECT year, fuel, value FROM ${imp_dep} WHERE geo = 'EU27_2020' ORDER BY year, fuel
```

<AspectRatio let:height>
<LineChart data={imp_eu} x=year y=value series=fuel xFmt='0' yFmt='0' yAxisTitle="Net imports, share of gross available energy (%)" chartAreaHeight={height}/>
</AspectRatio>

#### By country

Import dependency for all fuels, latest year, %. Negative values are net exporters.

```sql imp_latest
SELECT country, value FROM ${imp_dep}
WHERE member AND fuel = 'All fuels' AND year = (SELECT max(year) FROM ${imp_dep} WHERE geo = 'EU27_2020')
ORDER BY value DESC
```

<BarChart data={imp_latest} x=country y=value swapXY=true sort=false yFmt='0' yAxisTitle="Import dependency, all fuels (%)"/>

#### Oil origins by country

Share of each origin in the country's oil imports, %. Russian oil disappears from most countries after the 2022 embargo.

```sql imp_country_list
SELECT DISTINCT c.country FROM eurostat.nrg_ind_idooil AS o JOIN eurostat.countries AS c USING (geo)
WHERE c.member ORDER BY 1
```

<Dropdown data={imp_country_list} name=imp_country value=country title="Country" defaultValue="Germany"/>

```sql imp_oil_origin
SELECT o.year, coalesce(l.label, o.partner) AS origin, o.value
FROM eurostat.nrg_ind_idooil AS o
JOIN eurostat.countries AS c USING (geo)
LEFT JOIN eurostat.labels AS l ON l.dim = 'geo' AND l.code = o.partner
WHERE c.country = '${inputs.imp_country.value}'
ORDER BY o.year, origin
```

<BarChart data={imp_oil_origin} x=year y=value series=origin xFmt='0' yFmt='0.0' yAxisTitle="Share of oil imports (%)" title={inputs.imp_country.value}/>

#### Datasets

All Eurostat datasets in this group, with links to the Eurostat data browser.

```sql imp_datasets
SELECT code, title, data_start || '–' || data_end AS coverage, last_update, url
FROM eurostat.catalog WHERE page = 'import-dependency' ORDER BY line
```

<DataTable data={imp_datasets} rows=all>
	<Column id=code/>
	<Column id=title wrap=true/>
	<Column id=coverage/>
	<Column id=last_update title="Last update"/>
	<Column id=url contentType=link linkLabel="Eurostat ↗" openInNewTab=true title=" "/>
</DataTable>

## Oil

Oil is the EU's largest energy source, and diesel is most of it. Nearly all crude is imported, and member states hold emergency stocks against supply shocks.

Data: [`nrg_cb_oilm`](https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_oilm/default/table?lang=en), [`nrg_cb_cosm`](https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_cosm/default/table?lang=en), [`nrg_stk_oem`](https://ec.europa.eu/eurostat/databrowser/view/nrg_stk_oem/default/table?lang=en).

#### Deliveries by product

Gross inland deliveries, thousand tonnes a month. Jet fuel collapsed in 2020 and has since recovered.

```sql oil_products
SELECT month, CASE siec WHEN 'O4652' THEN 'Motor gasoline' WHEN 'O4671' THEN 'Gas oil and diesel'
                        WHEN 'O4661' THEN 'Jet fuel (kerosene)' WHEN 'O4630' THEN 'LPG' WHEN 'O4680' THEN 'Fuel oil' END AS product,
       value
FROM eurostat.nrg_cb_oilm WHERE geo = 'EU27_2020' ORDER BY month, product
```

<AspectRatio let:height>
<LineChart data={oil_products} x=month y=value series=product yFmt='#,##0' yAxisTitle="Thousand tonnes" chartAreaHeight={height}/>
</AspectRatio>

#### Crude import price

Volume-weighted average price of crude imports, USD per barrel. About twenty member states reported a price until 2019 and about nine since 2020, so recent values rest on fewer countries.

```sql oil_crude
WITH m AS (
    SELECT o.month, o.geo,
           max(o.value) FILTER (WHERE o.indic_nrg = 'VOL_THS_BBL') AS volume,
           max(o.value) FILTER (WHERE o.indic_nrg = 'AVGPRC_USD_BBL') AS price
    FROM eurostat.nrg_cb_cosm AS o JOIN eurostat.countries AS c USING (geo)
    WHERE c.member GROUP BY ALL
)
SELECT month,
       sum(price * volume) FILTER (WHERE price > 0) / sum(volume) FILTER (WHERE price > 0) AS usd_per_bbl,
       count(*) FILTER (WHERE price > 0) AS reporting_countries,
       sum(volume) / 1000 AS million_bbl
FROM m WHERE volume > 0
GROUP BY month ORDER BY month
```

<AspectRatio let:height>
<LineChart data={oil_crude} x=month y=usd_per_bbl yFmt='0' yAxisTitle="USD per barrel" chartAreaHeight={height}/>
</AspectRatio>

#### Crude imports

Crude oil imports of all reporting member states, million barrels a month.

<AspectRatio let:height>
<BarChart data={oil_crude} x=month y=million_bbl yFmt='#,##0' yAxisTitle="Crude imports, million barrels" chartAreaHeight={height}/>
</AspectRatio>

#### Emergency stocks

Emergency stocks in days, at each country's latest reported month. The EU requires at least 90 days of net imports or 61 days of consumption, whichever is greater.

```sql oil_stocks
SELECT c.country, s.value AS days
FROM eurostat.nrg_stk_oem AS s JOIN eurostat.countries AS c USING (geo)
WHERE c.member
QUALIFY s.month = max(s.month) OVER (PARTITION BY c.country)
ORDER BY days DESC
```

<BarChart data={oil_stocks} x=country y=days swapXY=true sort=false yFmt='0' yAxisTitle="Emergency stocks, days equivalent">
	<ReferenceLine y=90 label="90 days"/>
</BarChart>

#### Datasets

All Eurostat datasets in this group, with links to the Eurostat data browser.

```sql oil_datasets
SELECT code, title, data_start || '–' || data_end AS coverage, last_update, url
FROM eurostat.catalog WHERE page = 'oil' ORDER BY line
```

<DataTable data={oil_datasets} rows=all>
	<Column id=code/>
	<Column id=title wrap=true/>
	<Column id=coverage/>
	<Column id=last_update title="Last update"/>
	<Column id=url contentType=link linkLabel="Eurostat ↗" openInNewTab=true title=" "/>
</DataTable>

## Gas

EU gas use fell sharply after Russia cut supplies in 2022 and has stayed lower since. Norway is now the largest supplier, and imports from the United States have more than doubled.

Data: [`nrg_cb_gasm`](https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_gasm/default/table?lang=en), [`nrg_ti_gas`](https://ec.europa.eu/eurostat/databrowser/view/nrg_ti_gas/default/table?lang=en). Quantities are in petajoules, gross calorific value.

```sql gas_gas
SELECT month, CASE nrg_bal WHEN 'IC_OBS' THEN 'Inland consumption' WHEN 'IPRD' THEN 'Production' WHEN 'IMP' THEN 'Imports' END AS flow,
       value / 1000 AS pj, geo
FROM eurostat.nrg_cb_gasm
```

```sql gas_kpi
WITH c AS (SELECT month, pj FROM ${gas_gas} WHERE geo = 'EU27_2020' AND flow = 'Inland consumption'),
     last AS (SELECT max(month) AS m FROM c)
SELECT strftime((SELECT m FROM last), '%b %Y') AS latest,
       sum(pj) FILTER (WHERE month > (SELECT m FROM last) - INTERVAL 12 MONTH) AS last_12m,
       sum(pj) FILTER (WHERE month > (SELECT m FROM last) - INTERVAL 12 MONTH) /
       sum(pj) FILTER (WHERE month BETWEEN DATE '2019-01-01' AND DATE '2021-12-01') * 3 - 1 AS vs_2019_21
FROM c
```

<BigValue data={gas_kpi} value=last_12m title="EU gas use, 12 months to {gas_kpi[0].latest}" fmt='#,##0" PJ"' comparison=vs_2019_21 comparisonFmt='+0.0%;-0.0%' comparisonTitle="vs 2019–21 average" downIsGood=true/>

#### Consumption and production

Monthly, PJ. Gaps in production are months with confidential country figures. Imports are left out because the EU series includes trade between member states.

```sql gas_eu
SELECT month, flow, pj FROM ${gas_gas} WHERE geo = 'EU27_2020' AND flow <> 'Imports' ORDER BY month, flow
```

<AspectRatio let:height>
<LineChart data={gas_eu} x=month y=pj series=flow yFmt='#,##0' yAxisTitle="PJ per month" chartAreaHeight={height}/>
</AspectRatio>

#### Seasonal cycle

Consumption by calendar month for the last six years, PJ.

```sql gas_season
SELECT month(month) AS month_of_year, strftime(month, '%b') AS month_name, year(month)::VARCHAR AS year, pj FROM ${gas_gas}
WHERE geo = 'EU27_2020' AND flow = 'Inland consumption'
  AND year(month) > (SELECT max(year(month)) FROM ${gas_gas} WHERE geo = 'EU27_2020') - 6
ORDER BY month_of_year, year
```

<AspectRatio let:height>
<LineChart data={gas_season} x=month_name xType=category sort=false y=pj series=year yFmt='#,##0' xAxisTitle="Month" yAxisTitle="PJ" chartAreaHeight={height}/>
</AspectRatio>

#### Imports by origin

Imports from outside the EU, PJ: the six largest origins since 2015, with the rest grouped.

```sql gas_origin
WITH ext AS (
    SELECT t.year, t.partner, t.value / 1000 AS pj FROM eurostat.nrg_ti_gas AS t
    WHERE length(t.partner) = 2 AND t.partner NOT IN (SELECT geo FROM eurostat.countries)
),
top AS (SELECT partner FROM ext WHERE year >= 2015 GROUP BY partner ORDER BY sum(pj) DESC LIMIT 6)
SELECT e.year, CASE WHEN e.partner IN (SELECT partner FROM top) THEN coalesce(l.label, e.partner) ELSE 'Other and unspecified' END AS origin,
       sum(e.pj) AS pj
FROM ext AS e LEFT JOIN eurostat.labels AS l ON l.dim = 'geo' AND l.code = e.partner
WHERE e.year >= 2010
GROUP BY ALL ORDER BY e.year, origin
```

<AspectRatio let:height>
<BarChart data={gas_origin} x=year y=pj series=origin xFmt='0' yFmt='#,##0' yAxisTitle="PJ" chartAreaHeight={height}/>
</AspectRatio>

#### Datasets

All Eurostat datasets in this group, with links to the Eurostat data browser.

```sql gas_datasets
SELECT code, title, data_start || '–' || data_end AS coverage, last_update, url
FROM eurostat.catalog WHERE page = 'natural-gas' ORDER BY line
```

<DataTable data={gas_datasets} rows=all>
	<Column id=code/>
	<Column id=title wrap=true/>
	<Column id=coverage/>
	<Column id=last_update title="Last update"/>
	<Column id=url contentType=link linkLabel="Eurostat ↗" openInNewTab=true title=" "/>
</DataTable>

## Electricity

Close to half of the EU's electricity is now renewable. Wind is the largest renewable source, and solar is growing fastest.

Data: [`nrg_cb_pem`](https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_pem/default/table?lang=en), [`nrg_inf_epc`](https://ec.europa.eu/eurostat/databrowser/view/nrg_inf_epc/default/table?lang=en), [`nrg_inf_bt`](https://ec.europa.eu/eurostat/databrowser/view/nrg_inf_bt/default/table?lang=en).

```sql elc_gen
SELECT p.month, p.geo, c.country, p.value / 1000 AS twh,
       CASE p.siec WHEN 'C0000' THEN 'Coal' WHEN 'G3000' THEN 'Gas' WHEN 'O4000XBIO' THEN 'Oil'
            WHEN 'N9000' THEN 'Nuclear' WHEN 'RA100' THEN 'Hydro' WHEN 'RA300' THEN 'Wind' WHEN 'RA400' THEN 'Solar'
            WHEN 'CF_R' THEN 'Bioenergy' WHEN 'TOTAL' THEN 'Total' ELSE 'Other' END AS fuel
FROM eurostat.nrg_cb_pem AS p JOIN eurostat.countries AS c USING (geo)
WHERE p.month >= DATE '2017-01-01'
```

```sql elc_kpi
WITH eu AS (SELECT * FROM ${elc_gen} WHERE geo = 'EU27_2020'),
     last AS (SELECT max(month) AS m FROM eu WHERE fuel = 'Total'),
     y AS (SELECT fuel, sum(twh) AS twh FROM eu WHERE month > (SELECT m FROM last) - INTERVAL 12 MONTH GROUP BY fuel)
SELECT strftime((SELECT m FROM last), '%b %Y') AS latest,
       (SELECT twh FROM y WHERE fuel = 'Total') AS total,
       (SELECT sum(twh) FROM y WHERE fuel IN ('Hydro', 'Wind', 'Solar', 'Bioenergy')) / (SELECT twh FROM y WHERE fuel = 'Total') AS renewable_share,
       (SELECT twh FROM y WHERE fuel = 'Wind') / (SELECT twh FROM y WHERE fuel = 'Total') AS wind_share,
       (SELECT twh FROM y WHERE fuel = 'Solar') / (SELECT twh FROM y WHERE fuel = 'Total') AS solar_share
```

<BigValue data={elc_kpi} value=total title="EU net generation, 12 months to {elc_kpi[0].latest}" fmt='#,##0" TWh"'/>
<BigValue data={elc_kpi} value=renewable_share title="Renewable share" fmt=pct1/>
<BigValue data={elc_kpi} value=wind_share title="Wind" fmt=pct1/>
<BigValue data={elc_kpi} value=solar_share title="Solar" fmt=pct1/>

#### Generation by fuel

Net generation, TWh a month, since 2017, when the monthly breakdown by fuel starts. Solar peaks every summer; coal and gas fill the winters.

```sql elc_eu
SELECT month, fuel, sum(twh) AS twh FROM ${elc_gen} WHERE geo = 'EU27_2020' AND fuel <> 'Total'
GROUP BY ALL ORDER BY month, fuel
```

<AspectRatio let:height>
<AreaChart data={elc_eu} x=month y=twh series=fuel type=stacked yFmt='#,##0' yAxisTitle="TWh per month" chartAreaHeight={height}/>
</AspectRatio>

#### Mix by country

Share of each fuel in net generation, full calendar years, %.

```sql elc_country_list
SELECT DISTINCT country FROM ${elc_gen} ORDER BY country
```

<Dropdown data={elc_country_list} name=elc_country value=country title="Country" defaultValue="Germany"/>

```sql elc_mix
WITH y AS (
    SELECT year(month) AS year, fuel, sum(twh) AS twh, count(DISTINCT month) AS months
    FROM ${elc_gen} WHERE country = '${inputs.elc_country.value}' AND fuel <> 'Total' GROUP BY ALL
),
full_years AS (SELECT year FROM y GROUP BY year HAVING max(months) = 12)
SELECT year, fuel, 100 * twh / sum(twh) OVER (PARTITION BY year) AS share
FROM y WHERE year IN (SELECT year FROM full_years) ORDER BY year, fuel
```

<AspectRatio let:height>
<AreaChart data={elc_mix} x=year y=share series=fuel type=stacked xFmt='0' yFmt='0.0' yMax=100 yAxisTitle="Share of net generation (%)" title={inputs.elc_country.value} chartAreaHeight={height}/>
</AspectRatio>

#### Installed capacity

Net maximum electrical capacity, GW. Solar overtook every other technology in the 2020s.

```sql elc_capacity
SELECT year, CASE siec WHEN 'C0000' THEN 'Coal' WHEN 'G3000' THEN 'Gas' WHEN 'O4000' THEN 'Oil' WHEN 'N9000' THEN 'Nuclear'
                       WHEN 'RA100' THEN 'Hydro' WHEN 'RA300' THEN 'Wind' WHEN 'RA420' THEN 'Solar PV'
                       WHEN 'R5000_W6000' THEN 'Biofuels and waste' END AS technology,
       value / 1000 AS gw
FROM eurostat.nrg_inf_epc WHERE geo = 'EU27_2020' AND siec NOT IN ('TOTAL') ORDER BY year, technology
```

<AspectRatio let:height>
<LineChart data={elc_capacity} x=year y=gw series=technology xFmt='0' yFmt='#,##0' yAxisTitle="GW" chartAreaHeight={height}/>
</AspectRatio>

#### Battery storage

Battery power capacity, latest year, MW.

```sql elc_batteries
SELECT c.country, b.value AS mw FROM eurostat.nrg_inf_bt AS b JOIN eurostat.countries AS c USING (geo)
WHERE c.member AND b.value > 0 AND b.year = (SELECT max(year) FROM eurostat.nrg_inf_bt WHERE geo = 'EU27_2020')
ORDER BY mw DESC
```

<BarChart data={elc_batteries} x=country y=mw swapXY=true sort=false yFmt='#,##0' yAxisTitle="Battery power capacity, latest year (MW)"/>

#### Datasets

All Eurostat datasets in this group, with links to the Eurostat data browser.

```sql elc_datasets
SELECT code, title, data_start || '–' || data_end AS coverage, last_update, url
FROM eurostat.catalog WHERE page = 'electricity-and-heat' ORDER BY line
```

<DataTable data={elc_datasets} rows=all>
	<Column id=code/>
	<Column id=title wrap=true/>
	<Column id=coverage/>
	<Column id=last_update title="Last update"/>
	<Column id=url contentType=link linkLabel="Eurostat ↗" openInNewTab=true title=" "/>
</DataTable>

## Renewables & waste

Solar and wind capacity keep growing fast, but bioenergy, mostly wood, is still the largest renewable source by energy.

Data: [`nrg_inf_epcrw`](https://ec.europa.eu/eurostat/databrowser/view/nrg_inf_epcrw/default/table?lang=en), [`nrg_cb_rw`](https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_rw/default/table?lang=en), [`nrg_inf_stcs`](https://ec.europa.eu/eurostat/databrowser/view/nrg_inf_stcs/default/table?lang=en).

```sql rw_cap
SELECT r.year, r.geo, c.country, c.member, r.value / 1000 AS gw,
       CASE r.siec WHEN 'RA100' THEN 'Hydro' WHEN 'RA200' THEN 'Geothermal' WHEN 'RA310' THEN 'Onshore wind'
                   WHEN 'RA320' THEN 'Offshore wind' WHEN 'RA420' THEN 'Solar PV' WHEN 'R5100' THEN 'Solid biofuels'
                   WHEN 'R5300' THEN 'Biogases' WHEN 'W6000' THEN 'Waste' END AS technology
FROM eurostat.nrg_inf_epcrw AS r JOIN eurostat.countries AS c USING (geo)
```

```sql rw_kpi
SELECT max(year) AS year,
       arg_max(gw, year) FILTER (WHERE technology = 'Solar PV') AS solar,
       arg_max(gw, year) FILTER (WHERE technology = 'Onshore wind') + arg_max(gw, year) FILTER (WHERE technology = 'Offshore wind') AS wind,
       arg_max(gw, year) FILTER (WHERE technology = 'Hydro') AS hydro
FROM ${rw_cap} WHERE geo = 'EU27_2020'
```

<BigValue data={rw_kpi} value=solar title="EU solar PV, {rw_kpi[0].year}" fmt='#,##0" GW"'/>
<BigValue data={rw_kpi} value=wind title="Wind" fmt='#,##0" GW"'/>
<BigValue data={rw_kpi} value=hydro title="Hydro" fmt='#,##0" GW"'/>

#### Capacity by technology

Renewable electrical capacity, GW.

```sql rw_eu_cap
SELECT year, technology, gw FROM ${rw_cap} WHERE geo = 'EU27_2020' ORDER BY year, technology
```

<AspectRatio let:height>
<LineChart data={rw_eu_cap} x=year y=gw series=technology xFmt='0' yFmt='#,##0' yAxisTitle="GW" chartAreaHeight={height}/>
</AspectRatio>

#### Solar and wind by country

Installed capacity, latest year, GW.

```sql rw_by_country
SELECT country, CASE WHEN technology = 'Solar PV' THEN 'Solar PV' ELSE 'Wind' END AS technology, sum(gw) AS gw
FROM ${rw_cap}
WHERE member AND technology IN ('Solar PV', 'Onshore wind', 'Offshore wind')
  AND year = (SELECT max(year) FROM ${rw_cap} WHERE geo = 'EU27_2020')
GROUP BY ALL ORDER BY country
```

<BarChart data={rw_by_country} x=country y=gw series=technology swapXY=true yFmt='#,##0' yAxisTitle="Installed capacity, latest year (GW)"/>

#### Bioenergy and heat

Primary production of renewables other than hydro, wind and solar power, PJ. Ambient heat from heat pumps grows fastest.

```sql rw_prod
SELECT year, CASE siec WHEN 'R5110-5150_W6000RI' THEN 'Solid biofuels' WHEN 'R5200' THEN 'Liquid biofuels'
                       WHEN 'R5300' THEN 'Biogases' WHEN 'RA600' THEN 'Ambient heat (heat pumps)'
                       WHEN 'RA410' THEN 'Solar thermal' WHEN 'RA200' THEN 'Geothermal'
                       WHEN 'W6210' THEN 'Renewable municipal waste' END AS source,
       value / 1000 AS pj
FROM eurostat.nrg_cb_rw WHERE geo = 'EU27_2020' ORDER BY year, source
```

<AspectRatio let:height>
<AreaChart data={rw_prod} x=year y=pj series=source type=stacked xFmt='0' yFmt='#,##0' yAxisTitle="PJ" chartAreaHeight={height}/>
</AspectRatio>

#### Solar thermal

Solar thermal collector surface, latest year, thousand m².

```sql rw_stcs
SELECT c.country, s.value FROM eurostat.nrg_inf_stcs AS s JOIN eurostat.countries AS c USING (geo)
WHERE c.member AND s.value > 0 AND s.year = (SELECT max(year) FROM eurostat.nrg_inf_stcs WHERE geo = 'EU27_2020')
ORDER BY s.value DESC
```

<BarChart data={rw_stcs} x=country y=value swapXY=true sort=false yFmt='#,##0' yAxisTitle="Thousand m²"/>

#### Datasets

All Eurostat datasets in this group, with links to the Eurostat data browser.

```sql rw_datasets
SELECT code, title, data_start || '–' || data_end AS coverage, last_update, url
FROM eurostat.catalog WHERE page = 'renewables-and-wastes' ORDER BY line
```

<DataTable data={rw_datasets} rows=all>
	<Column id=code/>
	<Column id=title wrap=true/>
	<Column id=coverage/>
	<Column id=last_update title="Last update"/>
	<Column id=url contentType=link linkLabel="Eurostat ↗" openInNewTab=true title=" "/>
</DataTable>

## Coal

EU coal use is about a quarter of its 1990 level, after a short rebound in 2022 when coal stood in for scarce gas. Brown coal, mostly lignite, is still mined in a handful of countries.

Data: [`nrg_cb_sff`](https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_sff/default/table?lang=en), [`nrg_cb_sffm`](https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_sffm/default/table?lang=en). Quantities are in million tonnes.

```sql coal_sff
SELECT s.year, s.geo, c.country, c.member, s.value / 1000 AS mt,
       CASE s.siec WHEN 'C0100' THEN 'Hard coal' ELSE 'Brown coal' END AS coal,
       CASE s.nrg_bal WHEN 'IPRD' THEN 'Production' WHEN 'IMP' THEN 'Imports' WHEN 'IC_CAL' THEN 'Inland consumption' END AS flow
FROM eurostat.nrg_cb_sff AS s JOIN eurostat.countries AS c USING (geo)
```

```sql coal_kpi
SELECT max(year) AS year,
       arg_max(mt, year) FILTER (WHERE coal = 'Hard coal' AND flow = 'Inland consumption') AS hard,
       arg_max(mt, year) FILTER (WHERE coal = 'Brown coal' AND flow = 'Inland consumption') AS brown,
       arg_max(mt, year) FILTER (WHERE coal = 'Hard coal' AND flow = 'Imports') AS hard_imports
FROM ${coal_sff} WHERE geo = 'EU27_2020'
```

<BigValue data={coal_kpi} value=hard title="EU hard coal use, {coal_kpi[0].year}" fmt='#,##0" Mt"'/>
<BigValue data={coal_kpi} value=hard_imports title="Hard coal imports" fmt='#,##0" Mt"'/>
<BigValue data={coal_kpi} value=brown title="Brown coal use" fmt='#,##0" Mt"'/>

#### Supply and use

Production, imports and inland consumption of hard and brown coal, Mt.

```sql coal_eu
SELECT year, coal || ' · ' || flow AS series, mt FROM ${coal_sff} WHERE geo = 'EU27_2020' ORDER BY year, series
```

<AspectRatio let:height>
<LineChart data={coal_eu} x=year y=mt series=series xFmt='0' yFmt='#,##0' yAxisTitle="Million tonnes" chartAreaHeight={height}/>
</AspectRatio>

#### Monthly deliveries

Gross inland deliveries, Mt a month.

```sql coal_monthly
SELECT month, CASE siec WHEN 'C0100' THEN 'Hard coal' ELSE 'Brown coal' END AS coal, value / 1000 AS mt
FROM eurostat.nrg_cb_sffm WHERE geo = 'EU27_2020' ORDER BY month, coal
```

<AspectRatio let:height>
<LineChart data={coal_monthly} x=month y=mt series=coal yFmt='0.0' yAxisTitle="Million tonnes per month" chartAreaHeight={height}/>
</AspectRatio>

#### Production by country

Coal production, latest year, Mt.

```sql coal_producers
SELECT country, coal, mt FROM ${coal_sff}
WHERE member AND flow = 'Production' AND mt > 0 AND year = (SELECT max(year) FROM ${coal_sff} WHERE geo = 'EU27_2020')
ORDER BY country
```

<BarChart data={coal_producers} x=country y=mt series=coal swapXY=true yFmt='#,##0' yAxisTitle="Production, latest year (Mt)"/>

#### Datasets

All Eurostat datasets in this group, with links to the Eurostat data browser.

```sql coal_datasets
SELECT code, title, data_start || '–' || data_end AS coverage, last_update, url
FROM eurostat.catalog WHERE page = 'solid-fossil-fuels' ORDER BY line
```

<DataTable data={coal_datasets} rows=all>
	<Column id=code/>
	<Column id=title wrap=true/>
	<Column id=coverage/>
	<Column id=last_update title="Last update"/>
	<Column id=url contentType=link linkLabel="Eurostat ↗" openInNewTab=true title=" "/>
</DataTable>

## Hydrogen

The EU makes nearly all of its hydrogen from fossil fuels, mostly natural gas, and uses most of it in refineries. Electrolysis is still a few percent of production.

Data: [`nrg_cb_h2`](https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_h2/default/table?lang=en), [`nrg_ind_psth2`](https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_psth2/default/table?lang=en). Eurostat collects these statistics from 2022. Quantities are in petajoules.

```sql h2_routes
SELECT p.year, p.geo, c.country, c.member, p.value / 1000 AS pj,
       CASE p.nrg_tech WHEN 'NG' THEN 'Natural gas' WHEN 'OIL_PP' THEN 'Oil and petroleum products'
            WHEN 'SF' THEN 'Solid fossil fuels' WHEN 'REN' THEN 'Renewables (non-electric)'
            WHEN 'NRW' THEN 'Non-renewable waste' WHEN 'ELC_ELCYS' THEN 'Electrolysis'
            WHEN 'ELC_OTH' THEN 'Other electricity-based' WHEN 'OTH' THEN 'Other' END AS route
FROM eurostat.nrg_ind_psth2 AS p JOIN eurostat.countries AS c USING (geo)
```

```sql h2_kpi
WITH eu AS (SELECT * FROM ${h2_routes} WHERE geo = 'EU27_2020' AND year = (SELECT max(year) FROM ${h2_routes} WHERE geo = 'EU27_2020'))
SELECT max(year) AS year, sum(pj) AS total,
       sum(pj) FILTER (WHERE route = 'Natural gas') / sum(pj) AS gas_share,
       sum(pj) FILTER (WHERE route = 'Electrolysis') / sum(pj) AS electrolysis_share
FROM eu
```

<BigValue data={h2_kpi} value=total title="EU hydrogen production, {h2_kpi[0].year}" fmt='#,##0" PJ"'/>
<BigValue data={h2_kpi} value=gas_share title="Made from natural gas" fmt=pct1/>
<BigValue data={h2_kpi} value=electrolysis_share title="By electrolysis" fmt=pct1/>

#### Production by route

Production by technology, PJ. The EU total is published from 2024; country figures start in 2022.

```sql h2_eu_routes
SELECT year, route, pj FROM ${h2_routes} WHERE geo = 'EU27_2020' AND pj > 0 ORDER BY year, route
```

<BarChart data={h2_eu_routes} x=year y=pj series=route xFmt='0' yFmt='#,##0' yAxisTitle="PJ"/>

#### Uses

Main uses of hydrogen, latest year, PJ.

```sql h2_uses
SELECT CASE nrg_bal WHEN 'TI_RPI_RI' THEN 'Refineries' WHEN 'TI_AMMP' THEN 'Ammonia production'
                    WHEN 'FC_NE' THEN 'Final use, non-energy' WHEN 'FC_E' THEN 'Final use, energy' END AS use,
       value / 1000 AS pj
FROM eurostat.nrg_cb_h2
WHERE geo = 'EU27_2020' AND siec = 'HYD' AND nrg_bal IN ('TI_RPI_RI', 'TI_AMMP', 'FC_NE', 'FC_E')
  AND year = (SELECT max(year) FROM eurostat.nrg_cb_h2 WHERE geo = 'EU27_2020')
ORDER BY pj DESC
```

<BarChart data={h2_uses} x=use y=pj swapXY=true sort=false yFmt='#,##0' yAxisTitle="PJ"/>

#### Production by country

Hydrogen production by technology, latest year, PJ.

```sql h2_producers
SELECT country, route, pj FROM ${h2_routes}
WHERE member AND pj > 0 AND year = (SELECT max(year) FROM ${h2_routes} WHERE geo = 'EU27_2020')
ORDER BY country
```

<BarChart data={h2_producers} x=country y=pj series=route swapXY=true yFmt='#,##0' yAxisTitle="Hydrogen production, latest year (PJ)"/>

#### Datasets

All Eurostat datasets in this group, with links to the Eurostat data browser.

```sql h2_datasets
SELECT code, title, data_start || '–' || data_end AS coverage, last_update, url
FROM eurostat.catalog WHERE page = 'hydrogen' ORDER BY line
```

<DataTable data={h2_datasets} rows=all>
	<Column id=code/>
	<Column id=title wrap=true/>
	<Column id=coverage/>
	<Column id=last_update title="Last update"/>
	<Column id=url contentType=link linkLabel="Eurostat ↗" openInNewTab=true title=" "/>
</DataTable>

## Final use

Fossil fuels still dominate final energy use: oil runs transport and gas heats many homes. Electricity supplies almost a quarter of the total.

Data: [`nrg_ind_fecf`](https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_fecf/default/table?lang=en), [`nrg_d_hhq`](https://ec.europa.eu/eurostat/databrowser/view/nrg_d_hhq/default/table?lang=en).

```sql fec_fecf
SELECT f.year, f.geo, c.country, c.member, f.value AS share,
       CASE f.nrg_bal WHEN 'FC_E' THEN 'All sectors' WHEN 'FC_IND_E' THEN 'Industry' WHEN 'FC_TRA_E' THEN 'Transport'
                      WHEN 'FC_OTH_CP_E' THEN 'Services' WHEN 'FC_OTH_HH_E' THEN 'Households' END AS sector,
       CASE f.siec WHEN 'C0000X0350-0370' THEN 'Solid fossil fuels' WHEN 'G3000' THEN 'Natural gas'
                   WHEN 'O4000XBIO' THEN 'Oil' WHEN 'RA000' THEN 'Renewables and biofuels'
                   WHEN 'E7000' THEN 'Electricity' WHEN 'H8000' THEN 'Heat' WHEN 'X9900' THEN 'Other' END AS fuel
FROM eurostat.nrg_ind_fecf AS f JOIN eurostat.countries AS c USING (geo)
```

```sql fec_kpi
SELECT max(year) AS year,
       arg_max(share, year) FILTER (WHERE sector = 'All sectors' AND fuel = 'Electricity') / 100 AS electricity,
       arg_max(share, year) FILTER (WHERE sector = 'Transport' AND fuel = 'Oil') / 100 AS transport_oil,
       arg_max(share, year) FILTER (WHERE sector = 'Households' AND fuel = 'Natural gas') / 100 AS household_gas
FROM ${fec_fecf} WHERE geo = 'EU27_2020'
```

<BigValue data={fec_kpi} value=electricity title="Electricity share of EU final use, {fec_kpi[0].year}" fmt=pct1/>
<BigValue data={fec_kpi} value=transport_oil title="Oil share in transport" fmt=pct1/>
<BigValue data={fec_kpi} value=household_gas title="Gas share in households" fmt=pct1/>

#### Fuel mix by sector

Share of each fuel in final energy consumption, %. Pick a sector and a country.

<ButtonGroup name=fec_sector>
	<ButtonGroupItem valueLabel="All sectors" value="All sectors" default/>
	<ButtonGroupItem valueLabel="Industry" value="Industry"/>
	<ButtonGroupItem valueLabel="Transport" value="Transport"/>
	<ButtonGroupItem valueLabel="Households" value="Households"/>
	<ButtonGroupItem valueLabel="Services" value="Services"/>
</ButtonGroup>

```sql fec_country_list
SELECT DISTINCT country FROM ${fec_fecf} ORDER BY country
```

<Dropdown data={fec_country_list} name=fec_country value=country title="Country" defaultValue="EU-27"/>

```sql fec_mix
SELECT year, fuel, share FROM ${fec_fecf}
WHERE country = '${inputs.fec_country.value}' AND sector = '${inputs.fec_sector}'
ORDER BY year, fuel
```

<AspectRatio let:height>
<AreaChart data={fec_mix} x=year y=share series=fuel type=stacked xFmt='0' yFmt='0.0' yMax=100 yAxisTitle="Share of final energy consumption (%)" title="{inputs.fec_country.value} · {inputs.fec_sector}" chartAreaHeight={height}/>
</AspectRatio>

#### Household end uses

Household final energy consumption by end use, PJ, since 2015 (earlier EU totals are incomplete). Space heating is over 60% of it.

```sql fec_end_use
SELECT year, CASE nrg_bal WHEN 'FC_OTH_HH_E_SH' THEN 'Space heating' WHEN 'FC_OTH_HH_E_SC' THEN 'Space cooling'
                          WHEN 'FC_OTH_HH_E_WH' THEN 'Water heating' WHEN 'FC_OTH_HH_E_CK' THEN 'Cooking'
                          WHEN 'FC_OTH_HH_E_LE' THEN 'Lighting and appliances' WHEN 'FC_OTH_HH_E_OE' THEN 'Other' END AS end_use,
       value / 1000 AS pj
FROM eurostat.nrg_d_hhq
WHERE geo = 'EU27_2020' AND siec = 'TOTAL' AND nrg_bal <> 'FC_OTH_HH_E' AND year >= 2015
ORDER BY year, end_use
```

<AspectRatio let:height>
<AreaChart data={fec_end_use} x=year y=pj series=end_use type=stacked xFmt='0' yFmt='#,##0' yAxisTitle="PJ" chartAreaHeight={height}/>
</AspectRatio>

#### Home heating by country

Fuels used for household space heating, latest year, %.

```sql fec_heating
WITH h AS (
    SELECT c.country, CASE h.siec WHEN 'SFF_P1000_S2000' THEN 'Coal and peat' WHEN 'G3000' THEN 'Natural gas'
                                 WHEN 'O4000' THEN 'Oil' WHEN 'RA000' THEN 'Renewables' WHEN 'E7000' THEN 'Electricity'
                                 WHEN 'H8000' THEN 'District heat' END AS fuel,
           h.value
    FROM eurostat.nrg_d_hhq AS h JOIN eurostat.countries AS c USING (geo)
    WHERE (c.member OR c.geo = 'EU27_2020') AND h.nrg_bal = 'FC_OTH_HH_E_SH'
      AND h.siec IN ('SFF_P1000_S2000', 'G3000', 'O4000', 'RA000', 'E7000', 'H8000')
      AND h.year = (SELECT max(year) FROM eurostat.nrg_d_hhq WHERE geo = 'EU27_2020')
)
SELECT country, fuel, 100 * value / sum(value) OVER (PARTITION BY country) AS share FROM h ORDER BY country, fuel
```

<BarChart data={fec_heating} x=country y=share series=fuel swapXY=true type=stacked100 yFmt='0' yAxisTitle="Share of household space heating (%)"/>

#### Datasets

All Eurostat datasets in this group, with links to the Eurostat data browser.

```sql fec_datasets
SELECT code, title, data_start || '–' || data_end AS coverage, last_update, url
FROM eurostat.catalog WHERE page = 'final-energy-consumption' ORDER BY line
```

<DataTable data={fec_datasets} rows=all>
	<Column id=code/>
	<Column id=title wrap=true/>
	<Column id=coverage/>
	<Column id=last_update title="Last update"/>
	<Column id=url contentType=link linkLabel="Eurostat ↗" openInNewTab=true title=" "/>
</DataTable>

## Power prices

Household electricity costs about 30% more than in 2020 and has barely fallen from its 2023 peak. Prices for businesses have eased more.

Data: [`nrg_pc_204`](https://ec.europa.eu/eurostat/databrowser/view/nrg_pc_204/default/table?lang=en), [`nrg_pc_205`](https://ec.europa.eu/eurostat/databrowser/view/nrg_pc_205/default/table?lang=en), [`nrg_pc_204_c`](https://ec.europa.eu/eurostat/databrowser/view/nrg_pc_204_c/default/table?lang=en). Households are consumption band DC (2,500–4,999 kWh a year); businesses band IC (500–1,999 MWh a year).

```sql ep_hh
SELECT p.semester, p.date, p.tax, p.currency, p.value, p.geo, c.country, c.member
FROM eurostat.nrg_pc_204 AS p JOIN eurostat.countries AS c USING (geo)
```

```sql ep_kpi
WITH eu AS (SELECT * FROM ${ep_hh} WHERE geo = 'EU27_2020' AND tax = 'I_TAX' AND currency = 'EUR')
SELECT max(semester) AS semester,
       arg_max(value, date) AS household,
       arg_max(value, date) / (SELECT value FROM eu WHERE date = (SELECT max(date) FROM eu) - INTERVAL 1 YEAR) - 1 AS yoy,
       (SELECT arg_max(value, date) FROM eurostat.nrg_pc_205 WHERE geo = 'EU27_2020') AS business
FROM eu
```

<BigValue data={ep_kpi} value=household title="EU household price, {ep_kpi[0].semester}" fmt='€0.000" /kWh"' comparison=yoy comparisonFmt='+0.0%;-0.0%' comparisonTitle="in a year" downIsGood=true/>
<BigValue data={ep_kpi} value=business title="Non-household, excl. VAT" fmt='€0.000" /kWh"'/>

#### Prices over time

Average price, EUR per kWh: households with all taxes, businesses excluding VAT.

```sql ep_eu
SELECT date, 'Households, all taxes' AS consumer, value FROM ${ep_hh} WHERE geo = 'EU27_2020' AND tax = 'I_TAX' AND currency = 'EUR'
UNION ALL
SELECT date, 'Non-households, excl. VAT', value FROM eurostat.nrg_pc_205 WHERE geo = 'EU27_2020'
ORDER BY date, consumer
```

<AspectRatio let:height>
<LineChart data={ep_eu} x=date y=value series=consumer yFmt='€0.00' yAxisTitle="EUR per kWh" chartAreaHeight={height}/>
</AspectRatio>

#### Household prices by country

Latest half-year, all taxes included. PPS adjusts for price levels in each country.

<ButtonGroup name=ep_currency>
	<ButtonGroupItem valueLabel="Euro" value="EUR" default/>
	<ButtonGroupItem valueLabel="PPS" value="PPS"/>
</ButtonGroup>

```sql ep_latest
SELECT country, value FROM ${ep_hh}
WHERE (member OR geo = 'EU27_2020') AND tax = 'I_TAX' AND currency = '${inputs.ep_currency}'
  AND date = (SELECT max(date) FROM ${ep_hh} WHERE geo = 'EU27_2020')
ORDER BY value DESC
```

<BarChart data={ep_latest} x=country y=value swapXY=true sort=false yFmt='0.000' yAxisTitle="{inputs.ep_currency} per kWh, {ep_kpi[0].semester}"/>

#### Price components

Household price by component, latest year, EUR per kWh. Negative values are allowances, such as the 2022–23 price relief.

```sql ep_components
SELECT c.country, CASE p.nrg_prc WHEN 'NRG_SUP' THEN 'Energy and supply' WHEN 'NETC' THEN 'Network costs'
                                 WHEN 'TAX_FEE_LEV_CHRG' THEN 'Taxes, fees and levies' WHEN 'VAT' THEN 'VAT' END AS component,
       p.value
FROM eurostat.nrg_pc_204_c AS p JOIN eurostat.countries AS c USING (geo)
WHERE (c.member OR c.geo = 'EU27_2020') AND p.year = (SELECT max(year) FROM eurostat.nrg_pc_204_c WHERE geo = 'EU27_2020')
ORDER BY c.country, component
```

<BarChart data={ep_components} x=country y=value series=component swapXY=true yFmt='0.000' yAxisTitle="EUR per kWh"/>

#### Datasets

All Eurostat datasets in this group, with links to the Eurostat data browser.

```sql ep_datasets
SELECT code, title, data_start || '–' || data_end AS coverage, last_update, url
FROM eurostat.catalog WHERE page = 'electricity-prices' ORDER BY line
```

<DataTable data={ep_datasets} rows=all>
	<Column id=code/>
	<Column id=title wrap=true/>
	<Column id=coverage/>
	<Column id=last_update title="Last update"/>
	<Column id=url contentType=link linkLabel="Eurostat ↗" openInNewTab=true title=" "/>
</DataTable>

## Gas prices

Household gas costs about 70% more than in 2020. Prices for businesses doubled by late 2022 and have since fallen back by more than a quarter.

Data: [`nrg_pc_202`](https://ec.europa.eu/eurostat/databrowser/view/nrg_pc_202/default/table?lang=en), [`nrg_pc_203`](https://ec.europa.eu/eurostat/databrowser/view/nrg_pc_203/default/table?lang=en), [`nrg_pc_202_c`](https://ec.europa.eu/eurostat/databrowser/view/nrg_pc_202_c/default/table?lang=en). Households are consumption band D2 (20–199 GJ a year); businesses band I3 (10,000–99,999 GJ a year). Prices are per kWh, gross calorific value.

```sql gp_hh
SELECT p.semester, p.date, p.tax, p.currency, p.value, p.geo, c.country, c.member
FROM eurostat.nrg_pc_202 AS p JOIN eurostat.countries AS c USING (geo)
```

```sql gp_kpi
WITH eu AS (SELECT * FROM ${gp_hh} WHERE geo = 'EU27_2020' AND tax = 'I_TAX' AND currency = 'EUR')
SELECT max(semester) AS semester,
       arg_max(value, date) AS household,
       arg_max(value, date) / (SELECT value FROM eu WHERE date = (SELECT max(date) FROM eu) - INTERVAL 1 YEAR) - 1 AS yoy,
       (SELECT arg_max(value, date) FROM eurostat.nrg_pc_203 WHERE geo = 'EU27_2020') AS business
FROM eu
```

<BigValue data={gp_kpi} value=household title="EU household price, {gp_kpi[0].semester}" fmt='€0.000" /kWh"' comparison=yoy comparisonFmt='+0.0%;-0.0%' comparisonTitle="in a year" downIsGood=true/>
<BigValue data={gp_kpi} value=business title="Non-household, excl. VAT" fmt='€0.000" /kWh"'/>

#### Prices over time

Average price, EUR per kWh: households with all taxes, businesses excluding VAT.

```sql gp_eu
SELECT date, 'Households, all taxes' AS consumer, value FROM ${gp_hh} WHERE geo = 'EU27_2020' AND tax = 'I_TAX' AND currency = 'EUR'
UNION ALL
SELECT date, 'Non-households, excl. VAT', value FROM eurostat.nrg_pc_203 WHERE geo = 'EU27_2020'
ORDER BY date, consumer
```

<AspectRatio let:height>
<LineChart data={gp_eu} x=date y=value series=consumer yFmt='€0.00' yAxisTitle="EUR per kWh" chartAreaHeight={height}/>
</AspectRatio>

#### Household prices by country

Latest half-year, all taxes included. PPS adjusts for price levels in each country.

<ButtonGroup name=gp_currency>
	<ButtonGroupItem valueLabel="Euro" value="EUR" default/>
	<ButtonGroupItem valueLabel="PPS" value="PPS"/>
</ButtonGroup>

```sql gp_latest
SELECT country, value FROM ${gp_hh}
WHERE (member OR geo = 'EU27_2020') AND tax = 'I_TAX' AND currency = '${inputs.gp_currency}'
  AND date = (SELECT max(date) FROM ${gp_hh} WHERE geo = 'EU27_2020')
ORDER BY value DESC
```

<BarChart data={gp_latest} x=country y=value swapXY=true sort=false yFmt='0.000' yAxisTitle="{inputs.gp_currency} per kWh, {gp_kpi[0].semester}"/>

#### Price components

Household price by component, latest year, EUR per kWh. Negative values are allowances.

```sql gp_components
SELECT c.country, CASE p.nrg_prc WHEN 'NRG_SUP' THEN 'Energy and supply' WHEN 'NETC' THEN 'Network costs'
                                 WHEN 'TAX_FEE_LEV_CHRG' THEN 'Taxes, fees and levies' WHEN 'VAT' THEN 'VAT' END AS component,
       p.value
FROM eurostat.nrg_pc_202_c AS p JOIN eurostat.countries AS c USING (geo)
WHERE (c.member OR c.geo = 'EU27_2020') AND p.year = (SELECT max(year) FROM eurostat.nrg_pc_202_c WHERE geo = 'EU27_2020')
ORDER BY c.country, component
```

<BarChart data={gp_components} x=country y=value series=component swapXY=true yFmt='0.000' yAxisTitle="EUR per kWh"/>

#### Datasets

All Eurostat datasets in this group, with links to the Eurostat data browser.

```sql gp_datasets
SELECT code, title, data_start || '–' || data_end AS coverage, last_update, url
FROM eurostat.catalog WHERE page = 'gas-prices' ORDER BY line
```

<DataTable data={gp_datasets} rows=all>
	<Column id=code/>
	<Column id=title wrap=true/>
	<Column id=coverage/>
	<Column id=last_update title="Last update"/>
	<Column id=url contentType=link linkLabel="Eurostat ↗" openInNewTab=true title=" "/>
</DataTable>

## Degree days

Winters are getting milder and summers hotter: the EU needs less heating and more cooling than in the 1980s.

Data: [`nrg_chdd_a`](https://ec.europa.eu/eurostat/databrowser/view/nrg_chdd_a/default/table?lang=en), [`nrg_chdd_m`](https://ec.europa.eu/eurostat/databrowser/view/nrg_chdd_m/default/table?lang=en). Degree days count how far daily temperatures fall below 15 °C (heating) or rise above 24 °C (cooling).

```sql dd_dd
SELECT d.year, d.indic_nrg, d.value, d.geo, c.country, c.member
FROM eurostat.nrg_chdd_a AS d JOIN eurostat.countries AS c USING (geo)
```

```sql dd_kpi
WITH eu AS (SELECT * FROM ${dd_dd} WHERE geo = 'EU27_2020')
SELECT max(year) AS last_year,
       avg(value) FILTER (WHERE indic_nrg = 'HDD' AND year > (SELECT max(year) FROM eu) - 10) AS hdd_recent,
       avg(value) FILTER (WHERE indic_nrg = 'HDD' AND year > (SELECT max(year) FROM eu) - 10)
         / avg(value) FILTER (WHERE indic_nrg = 'HDD' AND year BETWEEN 1980 AND 1989) - 1 AS hdd_change,
       avg(value) FILTER (WHERE indic_nrg = 'CDD' AND year > (SELECT max(year) FROM eu) - 10) AS cdd_recent,
       avg(value) FILTER (WHERE indic_nrg = 'CDD' AND year > (SELECT max(year) FROM eu) - 10)
         / avg(value) FILTER (WHERE indic_nrg = 'CDD' AND year BETWEEN 1980 AND 1989) - 1 AS cdd_change
FROM eu
```

<BigValue data={dd_kpi} value=hdd_recent title="EU heating degree days, last 10 years" fmt='#,##0' comparison=hdd_change comparisonFmt='+0%;-0%' comparisonTitle="vs 1980s" downIsGood=true/>
<BigValue data={dd_kpi} value=cdd_recent title="Cooling degree days, last 10 years" fmt='#,##0' comparison=cdd_change comparisonFmt='+0%;-0%' comparisonTitle="vs 1980s" downIsGood=true/>

#### Since 1980

Heating and cooling degree days a year.

```sql dd_eu
SELECT year, CASE indic_nrg WHEN 'HDD' THEN 'Heating degree days' ELSE 'Cooling degree days' END AS measure, value
FROM ${dd_dd} WHERE geo = 'EU27_2020' ORDER BY year
```

<AspectRatio let:height>
<LineChart data={dd_eu.filter(d => d.measure === 'Heating degree days')} x=year y=value xFmt='0' yFmt='#,##0' yAxisTitle="Heating degree days" chartAreaHeight={height}/>
</AspectRatio>

<AspectRatio let:height>
<BarChart data={dd_eu.filter(d => d.measure === 'Cooling degree days')} x=year y=value xFmt='0' yFmt='#,##0' yAxisTitle="Cooling degree days" chartAreaHeight={height}/>
</AspectRatio>

#### Monthly profile

Degree days by calendar month, the 1980s against the last ten years.

```sql dd_months
WITH m AS (SELECT month, indic_nrg, value FROM eurostat.nrg_chdd_m WHERE geo = 'EU27_2020'),
     last AS (SELECT max(year(month)) AS y FROM m)
SELECT month(month) AS month_of_year, strftime(month, '%b') AS month_name,
       CASE indic_nrg WHEN 'HDD' THEN 'Heating' ELSE 'Cooling' END || ' · ' ||
       CASE WHEN year(month) BETWEEN 1980 AND 1989 THEN '1980s' ELSE 'last 10 years' END AS series,
       avg(value) AS value
FROM m WHERE year(month) BETWEEN 1980 AND 1989 OR year(month) > (SELECT y FROM last) - 10
GROUP BY month_of_year, month_name, series ORDER BY month_of_year, series
```

<AspectRatio let:height>
<LineChart data={dd_months} x=month_name xType=category sort=false y=value series=series yFmt='#,##0' xAxisTitle="Month" yAxisTitle="Degree days" chartAreaHeight={height}/>
</AspectRatio>

#### Change by country

Change in degree days a year, last ten years against the 1980s.

```sql dd_change
WITH last AS (SELECT max(year) AS y FROM ${dd_dd})
SELECT country, CASE indic_nrg WHEN 'HDD' THEN 'Heating degree days' ELSE 'Cooling degree days' END AS measure,
       avg(value) FILTER (WHERE year > (SELECT y FROM last) - 10) - avg(value) FILTER (WHERE year BETWEEN 1980 AND 1989) AS change
FROM ${dd_dd} WHERE member GROUP BY ALL ORDER BY country
```

<BarChart data={dd_change} x=country y=change series=measure swapXY=true type=grouped yFmt='#,##0' yAxisTitle="Change in degree days a year, last 10 years vs 1980s"/>

#### Datasets

All Eurostat datasets in this group, with links to the Eurostat data browser.

```sql dd_datasets
SELECT code, title, data_start || '–' || data_end AS coverage, last_update, url
FROM eurostat.catalog WHERE page = 'degree-days' ORDER BY line
```

<DataTable data={dd_datasets} rows=all>
	<Column id=code/>
	<Column id=title wrap=true/>
	<Column id=coverage/>
	<Column id=last_update title="Last update"/>
	<Column id=url contentType=link linkLabel="Eurostat ↗" openInNewTab=true title=" "/>
</DataTable>
