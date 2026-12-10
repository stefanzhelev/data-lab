<script>
	import PageTitle from '#lib/PageTitle.svelte';
	// How people use Claude, from Anthropic's Economic Index: five periods of three weekly releases and
	// one monthly release, made comparable by the dbt models in dbt/models/anthropic-economic-index/
	// (run by Dagster, into DuckDB with its data in S3).
	// The SQL for each chart is in sources/anthropic-economic-index/; this page only draws the JSON.
	import BigValue from '#lib/BigValue.svelte';
	import ButtonGroup from '#lib/ButtonGroup.svelte';
	import Chart from '#lib/Chart.svelte';
	import { barChart, seriesChart } from '#lib/charts.js';
	import { objects, options } from '#lib/data.js';
	import DataTable from '#lib/DataTable.svelte';
	import Dropdown from '#lib/Dropdown.svelte';
	import { useSplit } from '#lib/split.svelte.js';
	import { _DEFAULT_COUNTRY, _DEFAULT_SOURCE, _DIR } from './+page.js';

	/** @type {import('./$types').PageProps} */
	let { data } = $props();

	const kpi = $derived(objects(data.kpi)[0]);
	const periods = $derived(objects(data.periods));
	const monthly = $derived(new Set(periods.filter((p) => p.cadence === 'month').map((p) => p.period)));

	// One source picked for every chart that has both (sections 1, 2 and 6).
	const SOURCES = ['Claude.ai', '1P API'];
	let source = $state(_DEFAULT_SOURCE);
	const useCase = useSplit(() => [`${_DIR}/use_case`, data.useCase], () => ({ source }));
	const collaboration = useSplit(() => [`${_DIR}/collaboration`, data.collaboration], () => ({ source }));
	const tasksTop = useSplit(() => [`${_DIR}/tasks_top`, data.tasksTop], () => ({ source }));

	let country = $state(_DEFAULT_COUNTRY);
	const countryTrend = useSplit(() => [`${_DIR}/country_trend`, data.countryTrend], () => ({ country }));

	/**
	 * A chart over the periods with a dashed line where the weekly releases end and the monthly one
	 * begins: its method differs, so values on either side don't compare one to one. A category axis
	 * would snap the line onto a period, so it is drawn on a hidden value axis laid over the categories
	 * (bars sit at the middle of their band, line points on its edges), halfway between the two periods.
	 * @param {import('#lib/data.js').Table} t first column = period
	 * @param {(p: any) => Record<string, any>} option
	 */
	function withBreak(t, option) {
		return (/** @type {import('#lib/palette.js').Palette} */ p) => {
			const o = option(p);
			const at = t.rows.findIndex((r) => monthly.has(r[0]));
			if (at <= 0) return o;
			const n = t.rows.length;
			const bars = o.series.some((/** @type {any} */ s) => s.type === 'bar');
			const between = {
				type: 'line',
				xAxisIndex: 1,
				data: [],
				silent: true,
				markLine: {
					silent: true,
					symbol: 'none',
					lineStyle: { color: p.muted, type: 'dashed', width: 1 },
					label: { color: p.muted, formatter: 'monthly release', position: 'insideEndTop' },
					data: [{ xAxis: at - 0.5 }]
				}
			};
			return {
				...o,
				xAxis: [o.xAxis, { type: 'value', show: false, min: bars ? -0.5 : 0, max: bars ? n - 0.5 : n - 1, axisPointer: { show: false } }],
				// the y axis stays at the left edge instead of crossing the hidden axis at 0
				yAxis: { ...o.yAxis, axisLine: { ...o.yAxis.axisLine, onZero: false } },
				series: [...o.series, between],
				// the legend lists the data series only, not the line's carrier
				legend: o.legend && { ...o.legend, data: o.series.map((/** @type {any} */ s) => s.name) }
			};
		};
	}

	const pct = { fmt: 'num1', unit: '%' };
	const periodColumns = $derived(periods.map((p) => ({ key: p.period, label: p.period, fmt: 'num2' })));
</script>

<PageTitle />
<p>
	<strong>How do people use Claude?</strong> Anthropic's
	<a href="https://www.anthropic.com/economic-index">Economic Index</a> classifies a privacy-preserving sample of
	conversations by task, purpose and how people work with Claude, and publishes the totals by country. Five periods
	from four releases (<a href="https://huggingface.co/datasets/Anthropic/EconomicIndex">data</a>, CC BY): three
	weeks from Aug 2025 to Feb 2026 and the months of April and May 2026. Claude.ai is the chat app; 1P API is
	Anthropic's API used directly by developers (without Claude Code).
</p>

<div class="panel row">
	<BigValue
		title="Conversations for work, {kpi.period}"
		value={kpi.work_share}
		fmt="pct1"
		comparison={kpi.work_change}
		comparisonTitle="vs {kpi.previous}"
	/>
	<BigValue
		title="Augmentation share"
		value={kpi.augmentation_share}
		fmt="pct1"
		comparison={kpi.augmentation_change}
		comparisonTitle="vs {kpi.previous}"
	/>
	<BigValue title="United States' share of usage" value={kpi.us_share} fmt="pct1" />
	<BigValue title="Countries published" value={kpi.countries} />
</div>

<p class="note">
	The dashed line on the charts over time marks the switch to the monthly release, which measures several things
	differently (section 7): compare within one side of it.
</p>

<h2>1 · What conversations are for</h2>
<p>
	Work, personal or coursework, as a share of conversations. Developers on the API use Claude for work far more than
	people in the chat app; the Aug 2025 release has no use cases.
</p>
<ButtonGroup label="Source" options={SOURCES} bind:value={source} />
<div class="panel">
	<Chart
		name="use-case-{source}"
		data={useCase.table}
		label="{source}: share of conversations by use case, per period"
		option={withBreak(useCase.table, seriesChart(useCase.table, { kind: 'bar', ...pct, yName: '% of conversations', max: 100 }))}
	/>
</div>

<h2>2 · Automation or augmentation</h2>
<p>
	Augmentation means working with Claude (iterating on a task, learning, validating); automation means handing it over
	(directing, or a feedback loop of fixes). About half of chat conversations augment; nearly all API traffic automates.
</p>
<div class="panel">
	<Chart
		name="augmentation-share"
		data={data.augmentation}
		label="Augmentation share of collaboration, Claude.ai and 1P API, per period"
		option={withBreak(
			data.augmentation,
			seriesChart(data.augmentation, { kind: 'line', ...pct, yName: 'Augmentation, % of conversations', min: 0, max: 100 })
		)}
	/>
</div>
<p>The six patterns behind it: the first two are automation, the next three augmentation.</p>
<ButtonGroup label="Source" options={SOURCES} bind:value={source} />
<div class="panel">
	<Chart
		name="collaboration-{source}"
		data={collaboration.table}
		label="{source}: share of conversations by collaboration pattern, per period"
		option={withBreak(
			collaboration.table,
			seriesChart(collaboration.table, { kind: 'bar', ...pct, yName: '% of conversations', max: 100 })
		)}
	/>
</div>

<h2>3 · Where Claude is used</h2>
<p>
	Claude.ai only (the API data has no location). Shares of worldwide usage in {kpi.period}. Usage that can't be placed
	in a country, and countries below Anthropic's publication threshold, stay in the total, so the published countries
	add up to less than 100%.
</p>
<div class="panel">
	<Chart
		name="usage-share-by-country"
		data={data.countries_share}
		label="Share of Claude.ai usage, top 20 countries, {kpi.period}"
		option={barChart(data.countries_share, { ...pct, xName: `Share of worldwide Claude.ai usage, ${kpi.period} (%)` })}
	/>
</div>
<p>
	Per working-age person, small rich countries lead: the Anthropic Usage Index divides a country's share of usage by
	its share of the world's 15–64 population, so 1 is usage in proportion to population.
</p>
<div class="panel">
	<Chart
		name="usage-per-capita-by-country"
		data={data.countries_per_capita}
		label="Anthropic Usage Index, top 20 countries, {kpi.period}"
		option={barChart(data.countries_per_capita, {
			fmt: 'num2',
			xName: `Usage per working-age person, ${kpi.period} (1 = proportional)`,
			marks: [{ value: 1, label: 'proportional' }]
		})}
	/>
</div>

<h2>4 · One country over time</h2>
<p>Pick a country: its share of worldwide usage, and what its conversations are for.</p>
<Dropdown label="Country" options={options(data.countryTrend.index, 'country')} bind:value={country} />
<div class="panel">
	<Chart
		name="usage-share-{country}"
		data={countryTrend.table}
		label="{country}: share of worldwide Claude.ai usage, per period"
		option={withBreak(
			countryTrend.table,
			seriesChart(countryTrend.table, {
				kind: 'line',
				series: ['usage_pct'],
				names: { usage_pct: 'Share of worldwide usage' },
				fmt: 'num2',
				unit: '%',
				yName: '% of worldwide usage',
				min: 0
			})
		)}
	/>
</div>
<div class="panel">
	<Chart
		name="use-case-{country}"
		data={countryTrend.table}
		label="{country}: share of conversations by use case, per period"
		option={withBreak(
			countryTrend.table,
			seriesChart(countryTrend.table, {
				kind: 'bar',
				series: ['Work', 'Personal', 'Coursework'],
				...pct,
				yName: '% of conversations',
				max: 100
			})
		)}
	/>
</div>

<h2>5 · US states</h2>
<p>
	The 15 states with the most usage per working-age person in {kpi.period}. Washington, DC leads; California has the
	largest share of US usage, about a fifth.
</p>
<div class="panel">
	<Chart
		name="usage-per-capita-us-states"
		data={data.us_states}
		label="Anthropic Usage Index, top 15 US states, {kpi.period}"
		option={barChart(data.us_states, {
			series: ['usage_per_capita_index'],
			names: { usage_per_capita_index: 'Usage per working-age person' },
			fmt: 'num2',
			xName: `Usage per working-age person, ${kpi.period} (1 = proportional)`,
			marks: [{ value: 1, label: 'proportional' }]
		})}
	/>
</div>

<h2>6 · The tasks</h2>
<p>
	The O*NET tasks (the US Department of Labor's list of what jobs involve) with the largest share of conversations in
	{kpi.period}. The monthly release assigns tasks differently: research and advice tasks jump from well under 1% to
	the top, so the weekly and monthly shares don't compare.
</p>
<ButtonGroup label="Source" options={SOURCES} bind:value={source} />
<div class="panel">
	<Chart
		name="top-tasks-{source}"
		data={tasksTop.table}
		label="{source}: top 15 O*NET tasks by share of conversations, {kpi.period}"
		option={barChart(tasksTop.table, { fmt: 'num2', unit: '%', xName: `Share of conversations, ${kpi.period} (%)` })}
	/>
</div>
<p>The 300 largest Claude.ai tasks in {kpi.period}, with their share (%) in every period.</p>
<div class="panel">
	<DataTable
		name="claude-ai-tasks-by-period"
		table={data.tasks_table}
		search
		columns={[{ key: 'task_name', label: 'Task', wrap: true }, ...periodColumns]}
	/>
</div>

<h2>7 · The method break</h2>
<p>
	The average conversation, per source and period. Between the last weekly period and the first monthly one, Claude.ai's
	estimated time with AI and its multitasking share more than double and AI autonomy drops: changes in how the monthly
	release classifies conversations rather than in how people use Claude. Task success isn't in the monthly release.
	Times are in hours without AI and minutes with it (the monthly release's units; the weekly releases don't say).
</p>
<div class="panel">
	<DataTable
		name="average-conversation-by-period"
		table={data.profile}
		rows={Infinity}
		columns={[
			{ key: 'source', label: 'Source' },
			{ key: 'period', label: 'Period' },
			{ key: 'ai_autonomy', label: 'AI autonomy (1–5)', fmt: 'num2' },
			{ key: 'human_education_years', label: 'Education needed (years)', fmt: 'num1' },
			{ key: 'human_only_time', label: 'Time without AI', fmt: 'num1' },
			{ key: 'human_with_ai_time', label: 'Time with AI', fmt: 'num1' },
			{ key: 'multitasking_pct', label: 'Multitasking (%)', fmt: 'num1' },
			{ key: 'task_success_pct', label: 'Task success (%)', fmt: 'num1' }
		]}
	/>
</div>

<h2>8 · The data behind it</h2>
<p>Every country published for {kpi.period}.</p>
<div class="panel">
	<DataTable
		name="claude-ai-usage-by-country"
		table={data.countries_table}
		search
		columns={[
			{ key: 'usage_rank', label: 'Rank' },
			{ key: 'country', label: 'Country' },
			{ key: 'usage_pct', label: 'Share of usage (%)', fmt: 'num2' },
			{ key: 'usage_per_capita_index', label: 'Usage Index', fmt: 'num2' },
			{ key: 'work_pct', label: 'Work (%)', fmt: 'num1' },
			{ key: 'automation_pct', label: 'Automation (%)', fmt: 'num1' },
			{ key: 'ai_autonomy', label: 'AI autonomy', fmt: 'num2' }
		]}
	/>
</div>
<p>
	How it's made: a Dagster job caches the releases at a pinned dataset commit, then runs a dbt project (<a
		href="https://github.com/stefanzhelev/data-lab/tree/main/dbt/models/anthropic-economic-index"
		>dbt/models/anthropic-economic-index</a
	>) into DuckDB (parquet in S3, a DuckDB catalog of views) that maps the weekly releases to the monthly
	release's metrics and writes four mart tables as parquet; <code>npm run sources</code> reads them and writes the small JSON files this page draws.
</p>

<style>
	.note {
		color: var(--muted);
		font-size: 0.9rem;
	}
</style>
