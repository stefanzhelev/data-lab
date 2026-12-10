<script>
	import PageTitle from '#lib/PageTitle.svelte';
	// The largest AI data centers, from Epoch AI's dataset: about a hundred sites, each with a dated
	// timeline of power, compute and cost that runs past today into announced plans. The dbt models in
	// dbt/models/epoch-ai-data-centers/ turn the timelines into month-end series; the SQL for each chart
	// is in sources/epoch-ai-data-centers/; this page only draws the JSON.
	import BigValue from '#lib/BigValue.svelte';
	import ButtonGroup from '#lib/ButtonGroup.svelte';
	import Chart from '#lib/Chart.svelte';
	import { barChart, seriesChart } from '#lib/charts.js';
	import { objects, options } from '#lib/data.js';
	import DataTable from '#lib/DataTable.svelte';
	import Dropdown from '#lib/Dropdown.svelte';
	import { useSplit } from '#lib/split.svelte.js';
	import { _DEFAULT_METRIC, _DEFAULT_SITE, _DIR } from './+page.js';

	/** @type {import('./$types').PageProps} */
	let { data } = $props();

	const kpi = $derived(objects(data.kpi)[0]);
	const sites = $derived(objects(data.sites_table));

	// One measure picked for both build-out charts (sections 1 and 2).
	const METRICS = ['IT power (GW)', 'H100 equivalents (millions)', 'Capital cost ($bn)'];
	let metric = $state(_DEFAULT_METRIC);
	const byOwner = useSplit(() => [`${_DIR}/buildout_owner`, data.byOwner], () => ({ metric }));
	const byCountry = useSplit(() => [`${_DIR}/buildout_country`, data.byCountry], () => ({ metric }));
	const fmtOf = (/** @type {string} */ m) => (m.startsWith('Capital') ? 'num0' : 'num1');

	let site = $state(_DEFAULT_SITE);
	const siteTimeline = useSplit(() => [`${_DIR}/site_timeline`, data.site], () => ({ data_center: site }));
	const siteInfo = $derived(sites.find((s) => s.data_center === site));

	/**
	 * The series columns of a wide table, largest in its last row first, "Other…" last: the pivots in
	 * the SQL come out in alphabetical order.
	 * @param {import('#lib/data.js').Table} t
	 */
	function bySize(t) {
		const last = t.rows.at(-1) ?? [];
		const names = t.columns.slice(1).map((name, i) => ({ name, v: Number(last[i + 1] ?? 0) }));
		const own = names.filter((n) => !n.name.startsWith('Other')).sort((a, b) => b.v - a.v);
		return [...own, ...names.filter((n) => n.name.startsWith('Other'))].map((n) => n.name);
	}

	/**
	 * A chart over time with the months after the snapshot date shaded, when its data runs past it: from
	 * there on the figures are planned or projected, not seen.
	 * @param {import('#lib/data.js').Table} t the chart's table, first column a date ('YYYY-MM[-DD]')
	 * @param {(p: any) => Record<string, any>} option
	 * @param {{step?: boolean}} [o] draw lines as steps (a site's figures hold until its next timeline row)
	 */
	function withToday(t, option, o = {}) {
		return (/** @type {import('#lib/palette.js').Palette} */ p) => {
			const opt = option(p);
			const [first, ...rest] = opt.series;
			const planned = String(t.rows.at(-1)?.[0] ?? '') > kpi.as_of_iso;
			return {
				...opt,
				series: [
					{
						...first,
						...(o.step ? { step: 'end' } : {}),
						markArea: planned && {
							silent: true,
							itemStyle: { color: p.muted, opacity: 0.12 },
							label: { color: p.muted, position: 'insideTopLeft', formatter: 'planned' },
							data: [[{ xAxis: kpi.as_of_iso }, { xAxis: 'max' }]]
						}
					},
					...rest.map((/** @type {any} */ s) => (o.step ? { ...s, step: 'end' } : s))
				]
			};
		};
	}

	// H100 equivalents the chip counts cover on the snapshot date, of the sites' total
	const chipH100e = $derived(objects(data.chip_designers).reduce((sum, d) => sum + d.h100e_millions, 0));

	// A site's IT power by date, held to the snapshot date when its timeline ends before it.
	const sitePower = $derived.by(() => {
		const rows = siteTimeline.table.rows.map((r) => [r[0], r[1]]);
		const last = rows.at(-1);
		if (last && last[0] < kpi.as_of_iso) rows.push([kpi.as_of_iso, last[1]]);
		return { columns: ['date', 'IT power (MW)'], rows };
	});
</script>

<PageTitle />
<p>
	<strong>How fast is AI compute being built?</strong>
	<a href="https://epoch.ai/data/ai-data-centers">Epoch AI</a> tracks {kpi.sites} of the largest AI data centers from
	satellite imagery, permits and company statements, each with a dated timeline of power, compute and cost that runs
	past today into what has been announced (<a href="https://epoch.ai/data/data-centers-documentation">documentation</a>,
	CC BY). Figures are for {kpi.as_of}; Epoch estimates these sites hold about half of the world's AI compute.
</p>

<div class="panel row">
	<BigValue title="IT power, {kpi.as_of}" value={kpi.it_power_gw} fmt="num1" suffix=" GW" />
	<BigValue title="H100 equivalents" value={kpi.h100e_millions} fmt="num1" suffix="M" />
	<BigValue title="Capital cost to date" value={kpi.capex_busd} fmt="num0" suffix=" $bn" />
	<BigValue title="In the United States" value={kpi.us_share} fmt="pct0" />
	<BigValue title="Planned by end of 2028" value={kpi.planned_2028_gw} fmt="num0" suffix=" GW" />
</div>

<p class="note">
	IT power is the servers, network and storage, without cooling. H100 equivalents count chips by their 8-bit peak
	performance relative to an Nvidia H100. Costs are in 2025 dollars, from Epoch's cost-per-watt model. The shaded
	months are plans, and only for sites already in the data. By Epoch's account, 80% of its power estimates are
	within a factor of 1.4.
</p>

<h2>1 · The build-out</h2>
<p>
	The sites' capacity at the end of each month, by who owns the chips (not necessarily the building). Capacity went
	from under half a gigawatt at the end of 2023 to {kpi.it_power_gw.toFixed(1)} GW now, and the announced expansions
	would more than double it again.
</p>
<ButtonGroup label="Measure" options={METRICS} bind:value={metric} />
<div class="panel">
	<Chart
		name="buildout-by-owner-{metric}"
		data={byOwner.table}
		label="{metric} of the tracked sites at each month end, by chip owner"
		option={withToday(
			byOwner.table,
			seriesChart(byOwner.table, { kind: 'area', xType: 'time', series: bySize(byOwner.table), fmt: fmtOf(metric), yName: metric })
		)}
	/>
</div>

<h2>2 · Where</h2>
<p>
	{Math.round(kpi.us_share * 100)}% of the tracked IT power is in the United States, and most of what is planned.
	Epoch's coverage leans to the US, so the rest of the world is under-counted.
</p>
<ButtonGroup label="Measure" options={METRICS} bind:value={metric} />
<div class="panel">
	<Chart
		name="buildout-by-country-{metric}"
		data={byCountry.table}
		label="{metric} of the tracked sites at each month end, United States, China and other countries"
		option={withToday(byCountry.table, seriesChart(byCountry.table, { kind: 'area', xType: 'time', fmt: fmtOf(metric), yName: metric }))}
	/>
</div>
<div class="panel">
	<Chart
		name="it-power-by-country"
		data={data.countries}
		label="IT power by country, built on {kpi.as_of} and planned, GW, countries with at least 0.1 GW"
		option={barChart(data.countries, { fmt: 'num1', unit: ' GW', xName: `IT power, GW: built on ${kpi.as_of}, and planned` })}
	/>
</div>

<h2>3 · Who owns and uses them</h2>
<p>
	The chip owners with the most IT power built or planned. Oracle, building OpenAI's Stargate sites, has most of its
	capacity still to come; Google has more of its TPU capacity built than planned.
</p>
<div class="panel">
	<Chart
		name="it-power-by-owner"
		data={data.owners}
		label="IT power by chip owner, built on {kpi.as_of} and planned, GW, 15 largest"
		option={barChart(data.owners, { fmt: 'num1', unit: ' GW', xName: `IT power, GW: built on ${kpi.as_of}, and planned` })}
	/>
</div>
<p>
	The AI labs training or serving on them, where known: the H100 equivalents of the sites that list each lab. A site
	shared by several labs counts in full for each (Colossus 2 lists four), so the bars overlap and don't add up.
</p>
<div class="panel">
	<Chart
		name="h100e-by-lab"
		data={data.users}
		label="H100 equivalents of the sites each AI lab uses, millions, {kpi.as_of}"
		option={barChart(data.users, {
			names: { h100e_millions: 'H100 equivalents (millions)' },
			fmt: 'num1',
			unit: 'M',
			xName: `H100 equivalents of the sites a lab uses, millions, ${kpi.as_of}`
		})}
	/>
</div>

<h2>4 · The largest sites</h2>
<p>The 20 largest sites by IT power today, and how much each plans to add.</p>
<div class="panel">
	<Chart
		name="largest-sites"
		data={data.sites_top}
		label="IT power of the 20 largest sites, built on {kpi.as_of} and planned, MW"
		option={barChart(data.sites_top, { fmt: 'num0', unit: ' MW', xName: `IT power, MW: built on ${kpi.as_of}, and planned` })}
	/>
</div>

<h2>5 · One site over time</h2>
<p>
	Pick a site: its IT power at every dated observation, and what Epoch saw or read at each. A figure holds until the
	next row.
</p>
<Dropdown label="Site" options={options(data.site.index, 'data_center')} bind:value={site} />
{#if siteInfo}
	<p class="note">
		{siteInfo.country}{siteInfo.owner ? ` · chips owned by ${siteInfo.owner}` : ''}{siteInfo.users
			? ` · used by ${siteInfo.users}`
			: ''} · rank {siteInfo.h100e_rank} by H100 equivalents
	</p>
{/if}
<div class="panel">
	<Chart
		name="site-it-power-{site}"
		data={siteTimeline.table}
		label="{site}: IT power at each timeline row, MW"
		option={withToday(
			sitePower,
			seriesChart(sitePower, { kind: 'line', xType: 'time', fmt: 'num0', unit: ' MW', yName: 'IT power (MW)', min: 0 }),
			{ step: true }
		)}
	/>
</div>
<div class="panel">
	<DataTable
		name="site-timeline-{site}"
		table={siteTimeline.table}
		rows={Infinity}
		columns={[
			{ key: 'date', label: 'Date' },
			{ key: 'stage', label: '' },
			{ key: 'it_power_mw', label: 'IT power (MW)', fmt: 'num0' },
			{ key: 'h100e_thousands', label: 'H100e (k)', fmt: 'num1' },
			{ key: 'capex_busd', label: 'Capital cost ($bn)', fmt: 'num1' },
			{ key: 'status', label: 'What was seen or announced', wrap: true }
		]}
	/>
</div>

<h2>6 · The chips</h2>
<p>
	H100 equivalents installed at the tracked sites, by chip type. Epoch has chip counts for sites holding
	{chipH100e.toFixed(1)}M of the {kpi.h100e_millions.toFixed(1)}M H100 equivalents, so this is lower than the
	build-out above. Most counts are Epoch's estimates from IT power and the chips a site likely uses; a company
	disclosed only about one in ten of Nvidia's.
</p>
<div class="panel">
	<Chart
		name="h100e-by-chip"
		data={data.chips}
		label="H100 equivalents installed at the tracked sites at each month end, millions, by chip type"
		option={withToday(
			data.chips,
			seriesChart(data.chips, { kind: 'area', xType: 'time', series: bySize(data.chips), fmt: 'num1', unit: 'M', yName: 'H100 equivalents (millions)' })
		)}
	/>
</div>
<div class="panel">
	<DataTable
		name="chips-by-designer"
		table={data.chip_designers}
		rows={Infinity}
		columns={[
			{ key: 'designer', label: 'Designer' },
			{ key: 'units_thousands', label: 'Chips (thousands)', fmt: 'num0' },
			{ key: 'h100e_millions', label: 'H100 equivalents (millions)', fmt: 'num2' },
			{ key: 'disclosed_pct', label: 'Disclosed by a company (%)', fmt: 'num1' }
		]}
	/>
</div>

<h2>7 · The data behind it</h2>
<p>Every site, ranked by H100 equivalents on {kpi.as_of}, with the last figures its timeline plans.</p>
<div class="panel">
	<DataTable
		name="ai-data-centers"
		table={data.sites_table}
		search
		columns={[
			{ key: 'h100e_rank', label: 'Rank' },
			{ key: 'data_center', label: 'Site' },
			{ key: 'country', label: 'Country' },
			{ key: 'owner', label: 'Chip owner' },
			{ key: 'users', label: 'Users', wrap: true },
			{ key: 'it_power_mw', label: 'IT power (MW)', fmt: 'num0' },
			{ key: 'h100e_thousands', label: 'H100e (k)', fmt: 'num1' },
			{ key: 'capex_busd', label: 'Capital cost ($bn)', fmt: 'num1' },
			{ key: 'first_power', label: 'First power' },
			{ key: 'planned_it_power_mw', label: 'Planned IT power (MW)', fmt: 'num0' },
			{ key: 'planned_by', label: 'Planned by' }
		]}
	/>
</div>
<p>
	How it's made: a Dagster job caches Epoch's download by date in S3, then runs a dbt project (<a
		href="https://github.com/stefanzhelev/data-lab/tree/main/dbt/models/epoch-ai-data-centers">dbt/models/epoch-ai-data-centers</a
	>) into DuckDB (parquet in S3, a DuckDB catalog of views) that turns each site's timeline into month-end figures and writes four mart
	tables as parquet; <code>npm run sources</code> reads them and writes the small JSON files this page draws.
</p>

<style>
	.note {
		color: var(--muted);
		font-size: 0.9rem;
	}
</style>
