<script>
	import PageTitle from '#lib/PageTitle.svelte';
	// How far AI has spread in Europe, from Eurostat's ICT usage surveys: enterprises using AI (by
	// country, size and sector, 2021-2025) and people using generative AI tools (2025). The dbt models in
	// dbt/models/eurostat-ai-adoption/ build the marts (run by Dagster, into DuckDB with its data in S3); the SQL for each
	// chart is in sources/eurostat-ai-adoption/; this page only draws the JSON.
	import BigValue from '#lib/BigValue.svelte';
	import Chart from '#lib/Chart.svelte';
	import { barChart, seriesChart } from '#lib/charts.js';
	import { objects, options } from '#lib/data.js';
	import DataTable from '#lib/DataTable.svelte';
	import Dropdown from '#lib/Dropdown.svelte';
	import { useSplit } from '#lib/split.svelte.js';
	import { _DEFAULT_COUNTRY, _DIR } from './+page.js';

	/** @type {import('./$types').PageProps} */
	let { data } = $props();

	const kpi = $derived(objects(data.kpi)[0]);
	const euMark = $derived([{ value: kpi.eu_ent_pct, label: `EU ${kpi.ent_year}` }]);
	const growth = $derived(kpi.eu_ent_pct / kpi.eu_ent_first_pct);

	/**
	 * A horizontal bar chart's height for its number of categories, so every label shows.
	 * @param {import('#lib/data.js').Table} t
	 * @param {number} bars bars per category
	 */
	const barsHeight = (t, bars) => 90 + t.rows.length * (8 + 9 * bars);

	let country = $state(_DEFAULT_COUNTRY);
	const trend = useSplit(() => [`${_DIR}/country_trend`, data.trend], () => ({ country }));
</script>

<PageTitle />
<p>
	<strong>How far has AI spread in Europe, and where is it lagging?</strong> Eurostat asks enterprises with 10 or
	more persons employed whether they use any AI technology (<a
		href="https://ec.europa.eu/eurostat/databrowser/view/isoc_eb_ai/default/table">isoc_eb_ai</a
	>,
	<a href="https://ec.europa.eu/eurostat/databrowser/view/isoc_eb_ain2/default/table">isoc_eb_ain2</a>), and since
	{kpi.ind_year} whether people aged 16-74 used generative AI tools (<a
		href="https://ec.europa.eu/eurostat/databrowser/view/isoc_ai_iaiu/default/table">isoc_ai_iaiu</a
	>). Source: Eurostat, CC BY 4.0.
</p>

<div class="panel row">
	<BigValue
		title="EU enterprises using AI, {kpi.ent_year}"
		value={kpi.eu_ent_pct / 100}
		fmt="pct0"
		comparison={kpi.eu_ent_pct - kpi.eu_ent_first_pct}
		comparisonFmt="num0"
		comparisonTitle="points since {kpi.ent_first_year}"
	/>
	<BigValue title="Large enterprises (250+)" value={kpi.eu_large_pct / 100} fmt="pct0" />
	<BigValue title="Small enterprises (10-49)" value={kpi.eu_small_pct / 100} fmt="pct0" />
	<BigValue title="People using generative AI, {kpi.ind_year}" value={kpi.eu_ind_pct / 100} fmt="pct0" />
	<BigValue title="{kpi.leader} vs {kpi.laggard}" value={kpi.leader_pct / kpi.laggard_pct} fmt="num0" suffix="×" />
</div>

<p class="note">
	Shares of enterprises are of those with 10+ persons employed outside agriculture, mining and finance; "using AI"
	means at least one of eight technologies (section 5). People are those aged 16-74 who used a generative AI tool in
	the three months before the survey. Values Eurostat withholds as confidential or unreliable are left out.
</p>

<h2>1 · The gap between countries</h2>
<p>
	One EU enterprise in five used AI in {kpi.ent_year}, {growth.toFixed(1)} times the share of {kpi.ent_first_year}.
	But the spread is wide: {kpi.leader} leads at {Math.round(kpi.leader_pct)}%, {kpi.laggard} trails at
	{Math.round(kpi.laggard_pct)}%, and {kpi.members_below_eu} of the 27 member states are below the EU's share. The
	Nordic and Benelux countries lead; the east and south of the EU trail.
</p>
<div class="panel">
	<Chart
		name="enterprises-ai-by-country"
		data={data.countries}
		height={barsHeight(data.countries, 2)}
		label="Enterprises using AI by country, {kpi.ent_first_year} and {kpi.ent_year}, % of enterprises with 10+ persons employed"
		option={barChart(data.countries, {
			grouped: true,
			fmt: 'num0',
			unit: '%',
			marks: euMark,
			series: ['2025', '2021'],
			xName: `Enterprises using AI, % (line: the EU in ${kpi.ent_year})`
		})}
	/>
</div>

<h2>2 · The gap between large and small firms</h2>
<p>
	The other gap is size. {Math.round(kpi.eu_large_pct)}% of the EU's large enterprises used AI in {kpi.ent_year},
	against {Math.round(kpi.eu_small_pct)}% of small ones, and the distance has grown with every survey: small firms,
	most of the economy, are where adoption is slowest.
</p>
<div class="panel">
	<Chart
		name="eu-ai-by-size"
		data={data.eu_by_size}
		label="EU enterprises using AI by size class, % of enterprises, survey years"
		option={seriesChart(data.eu_by_size, { kind: 'line', fmt: 'num0', unit: '%', yName: '% of enterprises', min: 0 })}
	/>
</div>
<p>Pick a country: its enterprises by size class, and the EU's share for comparison.</p>
<Dropdown label="Country" options={options(data.trend.index, 'country')} bind:value={country} />
<div class="panel">
	<Chart
		name="ai-by-size-{country}"
		data={trend.table}
		label="{country}: enterprises using AI by size class, and the EU, % of enterprises, survey years"
		option={seriesChart(trend.table, { kind: 'line', fmt: 'num0', unit: '%', yName: '% of enterprises', min: 0 })}
	/>
</div>

<h2>3 · People are ahead of firms</h2>
<p>
	{Math.round(kpi.eu_ind_pct)}% of people in the EU used generative AI tools in {kpi.ind_year}, and
	{Math.round(kpi.eu_ind_work_pct)}% for work: more than the share of enterprises using any AI, in every country
	surveyed. The countries where people use it most are mostly those where firms do too, but not always.
</p>
<div class="panel">
	<Chart
		name="people-vs-enterprises"
		data={data.people_vs_firms}
		height={barsHeight(data.people_vs_firms, 2)}
		label="People 16-74 using generative AI tools (and for work) and enterprises using AI, by country, {kpi.ind_year}, %"
		option={barChart(data.people_vs_firms, {
			grouped: true,
			fmt: 'num0',
			unit: '%',
			series: ['People using generative AI', 'Enterprises using AI'],
			xName: `%, ${kpi.ind_year}`
		})}
	/>
</div>
<p>
	Within the EU, use falls steeply with age and rises with education: students and ICT professionals use it most,
	manual workers, the retired and people over 65 least.
</p>
<div class="panel">
	<Chart
		name="people-by-group"
		data={data.people_groups}
		height={barsHeight(data.people_groups, 2)}
		label="People in the EU using generative AI tools, and for work, by group, {kpi.ind_year}, % of the group"
		option={barChart(data.people_groups, { grouped: true, fmt: 'num0', unit: '%', xName: `% of the group, EU, ${kpi.ind_year}` })}
	/>
</div>

<h2>4 · Sectors</h2>
<p>
	AI is a tool of the information economy first: in {kpi.ent_year} most firms in information and communication used
	it, against about one in ten in construction, transport and accommodation.
</p>
<div class="panel">
	<Chart
		name="ai-by-sector"
		data={data.sectors}
		height={barsHeight(data.sectors, 2)}
		label="EU enterprises using AI by economic activity, {kpi.ent_first_year} and {kpi.ent_year}, %"
		option={barChart(data.sectors, {
			grouped: true,
			fmt: 'num0',
			unit: '%',
			series: ['2025', '2021'],
			marks: euMark,
			xName: `Enterprises using AI, % (line: all sectors, ${kpi.ent_year})`
		})}
	/>
</div>

<h2>5 · Which AI</h2>
<p>
	Text mining and the generative technologies (language, image, video and audio generation) grew fastest after
	2023; robotics and autonomous machines stayed rare. Image, video and audio generation was first asked about in
	{kpi.ent_year}.
</p>
<div class="panel">
	<Chart
		name="ai-technologies"
		data={data.technologies}
		label="EU enterprises using each AI technology, % of enterprises, survey years"
		option={seriesChart(data.technologies, { kind: 'line', fmt: 'num0', unit: '%', yName: '% of enterprises', min: 0 })}
	/>
</div>

<h2>6 · What holds firms back</h2>
<p>
	Of the enterprises that considered AI but use none, most cite a lack of expertise. Legal uncertainty and data
	protection have become more common reasons since 2023; cost less. An enterprise can cite several, so the shares
	don't add up to 100.
</p>
<div class="panel">
	<Chart
		name="ai-barriers"
		data={data.barriers}
		height={barsHeight(data.barriers, 2)}
		label="Reasons EU enterprises that considered AI don't use it, 2023 and {kpi.ent_year}, % of those enterprises"
		option={barChart(data.barriers, {
			grouped: true,
			fmt: 'num0',
			unit: '%',
			series: ['2025', '2023'],
			xName: '% of enterprises that considered AI but use none'
		})}
	/>
</div>

<h2>7 · The data behind it</h2>
<p>
	Every country surveyed: enterprises in {kpi.ent_year}, people in {kpi.ind_year}. Gaps are percentage points from the
	EU.
</p>
<div class="panel">
	<DataTable
		name="european-ai-adoption"
		table={data.countries_table}
		search
		rows={Infinity}
		columns={[
			{ key: 'country', label: 'Country' },
			{ key: 'eu_rank', label: 'EU rank' },
			{ key: 'enterprises_ai_pct', label: 'Enterprises (%)', fmt: 'num1' },
			{ key: 'small_ai_pct', label: 'Small (%)', fmt: 'num1' },
			{ key: 'large_ai_pct', label: 'Large (%)', fmt: 'num1' },
			{ key: 'size_gap_pp', label: 'Large - small (pp)', fmt: 'num1' },
			{ key: 'enterprises_gap_to_eu_pp', label: 'Enterprises vs EU (pp)', fmt: 'num1' },
			{ key: 'individuals_genai_pct', label: 'People, gen. AI (%)', fmt: 'num1' },
			{ key: 'individuals_genai_work_pct', label: '… for work (%)', fmt: 'num1' },
			{ key: 'individuals_gap_to_eu_pp', label: 'People vs EU (pp)', fmt: 'num1' }
		]}
	/>
</div>
<p>
	How it's made: a Dagster job caches Eurostat's datasets by date, then runs a dbt project (<a
		href="https://github.com/stefanzhelev/data-lab/tree/main/dbt/models/eurostat-ai-adoption">dbt/models/eurostat-ai-adoption</a
	>) into DuckDB (parquet in S3, a DuckDB catalog of views) and writes five mart tables as parquet;
	<code>npm run sources</code> reads them and writes the small JSON files this page draws.
</p>

<style>
	.note {
		color: var(--muted);
		font-size: 0.9rem;
	}
</style>
