<script>
	import PageTitle from '#lib/PageTitle.svelte';
	// Electricity transition: the Evidence page (bi/evidence/pages/energy/electricity-transition/)
	// in SvelteKit + ECharts. Its SQL is in sources/energy/electricity-transition/, one file per
	// result, on the dbt mart of dbt/models/owid-energy/; this page only draws the JSON (+page.js loads it).
	import BigValue from '#lib/BigValue.svelte';
	import Chart from '#lib/Chart.svelte';
	import DataTable from '#lib/DataTable.svelte';
	import Dropdown from '#lib/Dropdown.svelte';
	import { objects, table } from '#lib/data.js';
	import { axis, legend, tooltip } from '#lib/echarts.js';
	import { format } from '#lib/format.js';
	import { PALETTES } from '#lib/palette.js';
	import { _DEFAULT_COUNTRY, _DIR } from './+page.js';

	/** @type {import('./$types').PageProps} */
	let { data } = $props();

	const kpi = $derived(objects(data.kpi)[0]);
	const sources = $derived(data.world_by_source.columns.slice(1)); // year, then one column per source

	// Chart 2's dropdown fetches the picked country's precomputed file (mix/<file>.json); the chart
	// keeps the previous country until it arrives.
	const files = $derived(new Map(data.countries.rows.map(([name, file]) => [name, file])));
	let country = $state(_DEFAULT_COUNTRY);
	/** @type {import('#lib/data.js').Table | null} */
	let picked = $state.raw(null);
	const mix = $derived(picked ?? data.mix);
	let shown = _DEFAULT_COUNTRY;
	$effect(() => {
		const want = country;
		if (want === shown) return;
		table(fetch, `${_DIR}/mix/${files.get(want)}`).then((t) => {
			if (country === want) ((picked = t), (shown = want));
		});
	});

	/** One line or stacked-area series per source, read from a wide table by column name. */
	const sourceSeries = (/** @type {Record<string, any>} */ extra) =>
		sources.map((name) => ({ type: 'line', name, encode: { x: 'year', y: name }, showSymbol: false, ...extra }));

	const regions = $derived([...new Set(data.wealth.rows.map((r) => r[1]))].sort());
	const decades = $derived([...new Set(data.decades.rows.map((r) => r[1]))].sort());
	const producers = $derived([...new Set(data.decades.rows.map((r) => r[0]))]); // largest first
</script>


<PageTitle />
<p>
	<strong>Who is moving off fossil electricity?</strong> Electricity generation by source for every country since
	1985, from <a href="https://github.com/owid/energy-data">Our World in Data</a> (CC BY 4.0). A Dagster job caches
	OWID's dataset by date and builds it with dbt (<a
		href="https://github.com/stefanzhelev/data-lab/tree/main/dbt/models/owid-energy">dbt/models/owid-energy</a
	>) into DuckDB with its data in S3; the Evidence and marimo versions of this page read a fixed copy of it
	(<a href="https://data.stefanzhelev.com/lab-input/energy/owid_energy.csv"><code>owid_energy.csv</code></a>) with the same SQL.
</p>

<div class="panel row">
	<BigValue title="World electricity, {kpi.year}" value={kpi.generation_twh} suffix=" TWh" />
	<BigValue
		title="Low-carbon share"
		value={kpi.low_carbon_share}
		fmt="pct1"
		comparison={kpi.low_carbon_change_10y}
		comparisonTitle="in 10 years"
	/>
	<BigValue title="Wind + solar share" value={kpi.wind_solar_share} fmt="pct1" />
	<BigValue title="Carbon intensity" value={kpi.carbon_intensity} suffix=" g/kWh" />
</div>

<h2>1 · World electricity by source</h2>
<p>Solar and wind take off after 2010; coal still grows in absolute terms.</p>
<div class="panel">
	<Chart
		name="world-electricity-by-source"
		data={data.world_by_source}
		label="World electricity generation by source, TWh"
		option={(p) => ({
			dataset: { dimensions: data.world_by_source.columns, source: data.world_by_source.rows },
			legend: legend(p),
			tooltip: tooltip(p, { trigger: 'axis', valueFormatter: (/** @type {number} */ v) => format(v, 'num0', { suffix: ' TWh' }) }),
			xAxis: axis(p, { type: 'category', boundaryGap: false }),
			yAxis: axis(p, { name: 'TWh' }),
			series: sourceSeries({ lineStyle: { width: 2 } })
		})}
	/>
</div>

<h2>2 · How one country's mix changed</h2>
<p>Pick a country: the UK swapped coal for gas and then wind; France has been nuclear since the 1980s.</p>
<Dropdown label="Country" options={data.countries.rows.map((r) => r[0])} bind:value={country} />
<div class="panel">
	<Chart
		name="electricity-mix-{files.get(country)}"
		data={mix}
		label="{country}: share of electricity generation by source"
		option={(p) => ({
			dataset: { dimensions: mix.columns, source: mix.rows },
			legend: legend(p),
			tooltip: tooltip(p, { trigger: 'axis', valueFormatter: (/** @type {number} */ v) => format(v, 'num1', { suffix: '%' }) }),
			xAxis: axis(p, { type: 'category', boundaryGap: false }),
			yAxis: axis(p, { name: 'Share of generation (%)', max: 100 }),
			series: sourceSeries({ stack: 'mix', areaStyle: { opacity: 0.9 }, lineStyle: { width: 0 } })
		})}
	/>
</div>

<h2>3 · Wind and solar leaders</h2>
<p>
	Countries generating at least 10 TWh a year. The leaders are small and windy or sunny, not the largest economies.
</p>
<div class="panel">
	<Chart
		name="wind-solar-leaders"
		data={data.leaders}
		label="Wind and solar share of electricity, top 15 countries"
		option={(p) => ({
			dataset: { dimensions: data.leaders.columns, source: data.leaders.rows },
			grid: { left: 8, right: 24, top: 8, bottom: 28, containLabel: true },
			tooltip: tooltip(p, { trigger: 'item', valueFormatter: (/** @type {number} */ v) => format(v, 'num1', { suffix: '%' }) }),
			xAxis: axis(p, { name: `Wind + solar share of electricity, ${kpi.year} (%)`, nameLocation: 'middle', nameGap: 28 }),
			yAxis: axis(p, { type: 'category', inverse: true }),
			series: [
				{
					type: 'bar',
					name: 'Wind + solar share',
					encode: { x: 'wind_solar_share', y: 'country' },
					barMaxWidth: 18,
					itemStyle: { color: p.brand, borderRadius: [0, 4, 4, 0] }
				}
			]
		})}
	/>
</div>

<h2>4 · Energy use rises with wealth</h2>
<p>
	Primary energy per person against GDP per person (log scales), sized by population. GDP data ends earlier than
	energy data, so this uses the latest year with GDP ({data.wealth.rows[0]?.[2]}).
</p>
<div class="panel">
	<Chart
		name="energy-and-wealth"
		data={data.wealth}
		label="Energy per person against GDP per person, by country"
		option={(p) => ({
			legend: legend(p),
			grid: { left: 8, right: 24, top: 64, bottom: 28, containLabel: true },
			tooltip: tooltip(p, {
				trigger: 'item',
				formatter: (/** @type {any} */ d) =>
					`<b>${d.name}</b> (${d.seriesName})<br>GDP per person: ${format(d.value[0], 'num0', { prefix: '$' })}` +
					`<br>Energy per person: ${format(d.value[1], 'num0', { suffix: ' kWh' })}` +
					`<br>Population: ${format(d.value[2])}`
			}),
			xAxis: axis(p, { type: 'log', name: 'GDP per person ($)', nameLocation: 'middle', nameGap: 28 }),
			yAxis: axis(p, { type: 'log', name: 'Energy per person (kWh)' }),
			series: regions.map((region) => ({
				type: 'scatter',
				name: region,
				data: data.wealth.rows
					.filter((r) => r[1] === region)
					.map(([name, , , gdp, energy, population]) => ({ name, value: [gdp, energy, population] })),
				symbolSize: (/** @type {number[]} */ v) => Math.max(6, Math.sqrt(v[2]) / 400),
				itemStyle: { opacity: 0.8, borderColor: p.surface, borderWidth: 1 }
			}))
		})}
	/>
</div>

<h2>5 · Who decarbonised, and when</h2>
<p>
	Average low-carbon share of electricity (nuclear + renewables) per decade, for the 20 largest producers. The 1980s
	cover 1985–89; the 2020s are incomplete.
</p>
<div class="panel">
	<Chart
		name="low-carbon-share-by-decade"
		data={data.decades}
		label="Low-carbon share of electricity per decade, 20 largest producers"
		option={(p) => ({
			grid: { left: 8, right: 16, top: 8, bottom: 56, containLabel: true },
			tooltip: tooltip(p, {
				trigger: 'item',
				formatter: (/** @type {any} */ d) =>
					`<b>${producers[d.value[1]]}</b>, ${decades[d.value[0]]}<br>Low-carbon share: ${format(d.value[2])}%`
			}),
			xAxis: axis(p, { type: 'category', data: decades, splitArea: { show: false } }),
			yAxis: axis(p, { type: 'category', data: producers, inverse: true }),
			visualMap: {
				min: 0,
				max: 100,
				orient: 'horizontal',
				left: 'center',
				bottom: 0,
				itemHeight: 160,
				text: ['100%', '0%'],
				textStyle: { color: p.muted },
				inRange: { color: p.sequential }
			},
			series: [
				{
					type: 'heatmap',
					name: 'Low-carbon share',
					// dark ink on the light end of the scale, white on the dark end
					data: data.decades.rows.map(([c, d, v]) => ({
						value: [decades.indexOf(d), producers.indexOf(c), v],
						label: { color: (p === PALETTES.dark ? v > 55 : v < 45) ? '#0b0b0b' : '#ffffff' }
					})),
					label: { show: true, formatter: (/** @type {any} */ d) => format(d.value[2]), fontSize: 11 },
					itemStyle: { borderColor: p.surface, borderWidth: 2, borderRadius: 2 }
				}
			]
		})}
	/>
</div>

<h2>6 · The data behind it</h2>
<p>Latest year, every country: generation, low-carbon share and carbon intensity.</p>
<div class="panel">
	<DataTable
		name="electricity-by-country-latest-year"
		table={data.latest_table}
		search
		columns={[
			{ key: 'country', label: 'Country' },
			{ key: 'region', label: 'Region' },
			{ key: 'generation_twh', label: 'Generation (TWh)', fmt: 'num1' },
			{ key: 'low_carbon_share', label: 'Low-carbon share (%)', fmt: 'num1' },
			{ key: 'carbon_intensity', label: 'Carbon intensity (g/kWh)', fmt: 'num0' }
		]}
	/>
</div>
