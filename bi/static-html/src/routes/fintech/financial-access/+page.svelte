<script>
	import PageTitle from '#lib/PageTitle.svelte';
	// Access to and use of financial services around the world, from the IMF's Financial Access Survey
	// (2004 on, ~190 countries): branches and ATMs, accounts and loans, mobile money, and the gap between
	// women and men. The dbt models in dbt/models/imf-financial-access/ build the marts; the SQL for each
	// chart is in sources/imf-financial-access/; this page only draws the JSON.
	import BigValue from '#lib/BigValue.svelte';
	import Chart from '#lib/Chart.svelte';
	import { barChart, seriesChart } from '#lib/charts.js';
	import { objects, options } from '#lib/data.js';
	import { format } from '#lib/format.js';
	import DataTable from '#lib/DataTable.svelte';
	import Dropdown from '#lib/Dropdown.svelte';
	import { useSplit } from '#lib/split.svelte.js';
	import { _DEFAULT_COUNTRY, _DEFAULT_METRIC, _DIR } from './+page.js';

	/** @type {import('./$types').PageProps} */
	let { data } = $props();

	const kpi = $derived(objects(data.kpi)[0]);
	/** A whole number with thousands separators, for the text. @param {number} v */
	const n = (v) => format(v, 'num0');

	/**
	 * A horizontal bar chart's height for its number of categories, so every label shows.
	 * @param {import('#lib/data.js').Table} t
	 * @param {number} bars bars per category
	 */
	const barsHeight = (t, bars) => 90 + t.rows.length * (8 + 9 * bars);

	let metric = $state(_DEFAULT_METRIC);
	const ranking = useSplit(() => [`${_DIR}/ranking`, data.ranking], () => ({ metric }));
	// the metrics in the order of the sections (access, use, digital), with the countries reporting each
	const metricCountries = $derived(Object.fromEntries(data.metric_options.rows));
	// small values (branches per 1,000 km², balances as % of GDP) need a decimal
	const rankingFmt = $derived(Math.max(...ranking.table.rows.map((r) => r[1])) < 20 ? 'num1' : 'num0');

	let country = $state(_DEFAULT_COUNTRY);
	const trend = useSplit(() => [`${_DIR}/country_trend`, data.trend], () => ({ country }));
	// countries where women hold as many deposit accounts per head as men, or more
	const atParity = $derived(data.gender.rows.filter((r) => r[1] >= 1).length);
	const hasAccounts = $derived(trend.table.rows.some((r) => r.slice(6).some((v) => v != null)));
</script>

<PageTitle />
<p>
	<strong>Who can reach a bank, and how is that changing?</strong> Every year the IMF asks central banks and
	regulators how many branches, ATMs, accounts and loans their financial systems have, and since the 2010s how
	much mobile money and mobile banking they handle: the
	<a href="https://data.imf.org/en/datasets/IMF.STA:FAS">Financial Access Survey</a> (FAS), {kpi.countries}
	countries from 2004 to {kpi.last_year}. Source: IMF, Financial Access Survey.
</p>

<div class="panel row">
	<BigValue
		title="Deposit accounts per 1,000 adults, {kpi.last_year}"
		value={kpi.deposit_accounts}
		fmt="num0"
		comparison={kpi.deposit_accounts - kpi.deposit_accounts_base}
		comparisonFmt="num0"
		comparisonTitle="since {kpi.base_year}"
	/>
	<BigValue
		title="Bank branches per 100,000 adults"
		value={kpi.branches}
		fmt="num1"
		comparison={kpi.branches - kpi.branches_peak}
		comparisonFmt="num1"
		comparisonTitle="since the peak in {kpi.branches_peak_year}"
	/>
	<BigValue title="ATMs per 100,000 adults" value={kpi.atms} fmt="num0" />
	<BigValue
		title="Mobile money accounts per 1,000 adults"
		value={kpi.mm_accounts}
		fmt="num0"
		comparison={kpi.mm_accounts - kpi.mm_accounts_base}
		comparisonFmt="num0"
		comparisonTitle="since {kpi.base_year}"
	/>
	<BigValue title="Women's deposit accounts per man's" value={kpi.women_ratio} fmt="num2" />
</div>

<p class="note">
	Each figure is the median country's in {kpi.last_year}, of those reporting the measure (mobile money:
	{kpi.mm_countries} countries; women and men: {kpi.gender_countries}). "Per 1,000 adults" counts accounts, not
	people: one person can hold several, so values above 1,000 are common. Bank figures are of commercial banks
	(deposit-taking corporations except the central bank). A few values in the source are scaling errors (loans of
	trillions of % of GDP) and are left out.
</p>

<h2>1 · Fewer branches, more ATMs</h2>
<p>
	The median country had the most bank branches per adult in {kpi.branches_peak_year}, about
	{kpi.branches_peak.toFixed(0)} per 100,000 adults; by {kpi.last_year} it had {kpi.branches.toFixed(1)}. ATMs
	kept spreading for a decade longer and have levelled off at about {n(kpi.atms)} per 100,000 adults:
	banking is moving off the street and onto phones.
</p>
<div class="panel">
	<Chart
		name="branches-and-atms"
		data={data.branches_atms}
		label="Commercial bank branches and ATMs per 100,000 adults, median country, {data.branches_atms.rows[0][0]}-{kpi.last_year}"
		option={seriesChart(data.branches_atms, { kind: 'line', fmt: 'num0', yName: 'per 100,000 adults', min: 0 })}
	/>
</div>

<h2>2 · More accounts</h2>
<p>
	Meanwhile accounts kept growing: the median country had {n(kpi.deposit_accounts_base)} deposit
	accounts per 1,000 adults in {kpi.base_year} and {n(kpi.deposit_accounts)} in {kpi.last_year}. Debit
	cards and loan accounts grew too, faster since 2020; credit cards did not.
</p>
<div class="panel">
	<Chart
		name="accounts-and-cards"
		data={data.accounts_trend}
		label="Deposit accounts, debit cards, loan accounts and credit cards at commercial banks per 1,000 adults, median country"
		option={seriesChart(data.accounts_trend, { kind: 'line', fmt: 'num0', yName: 'per 1,000 adults', min: 0 })}
	/>
</div>

<h2>3 · How countries compare</h2>
<p>
	Pick a measure: the 30 countries with the highest values, each country's latest from {kpi.last_year - 2} to
	{kpi.last_year}.
</p>
<Dropdown label="Measure" options={data.metric_options.rows.map((r) => r[0])} bind:value={metric} />
<div class="panel">
	<Chart
		name="ranking-{metric}"
		data={ranking.table}
		height={barsHeight(ranking.table, 1)}
		label="Top 30 countries: {metric}, latest value ({metricCountries[metric]} countries report it)"
		option={barChart(ranking.table, { fmt: rankingFmt, xName: metric })}
	/>
</div>

<h2>4 · Mobile money</h2>
<p>
	Where bank branches are scarce, phones filled the gap. In the {kpi.mm_countries} countries that report mobile
	money, the median had {n(kpi.mm_accounts)} registered accounts per 1,000 adults in {kpi.last_year},
	against {n(kpi.mm_accounts_base)} in {kpi.base_year}; fewer than half are active (used in the last 90
	days).
</p>
<div class="panel">
	<Chart
		name="mobile-money-accounts"
		data={data.mobile_money_trend}
		label="Registered and active mobile money accounts per 1,000 adults, median of the countries reporting"
		option={seriesChart(data.mobile_money_trend, { kind: 'line', fmt: 'num0', yName: 'per 1,000 adults', min: 0 })}
	/>
</div>
<p>
	In much of Africa, and in parts of Asia, there are now more mobile money accounts than bank deposit accounts,
	often several times as many.
</p>
<div class="panel">
	<Chart
		name="mobile-money-vs-banks"
		data={data.mobile_money}
		height={barsHeight(data.mobile_money, 2)}
		label="The 25 countries with the most mobile money accounts per 1,000 adults, and their bank deposit accounts, latest value"
		option={barChart(data.mobile_money, { grouped: true, fmt: 'num0', xName: 'accounts per 1,000 adults' })}
	/>
</div>

<h2>5 · Women and men</h2>
<p>
	About {kpi.gender_countries} countries report accounts by sex. In the median one, women held
	{kpi.women_ratio.toFixed(2)} deposit accounts for every one men held (per adult of each sex) in {kpi.last_year},
	and {kpi.women_loan_ratio.toFixed(2)} loan accounts: the gap is narrowing, faster for savings than for credit.
</p>
<div class="panel">
	<Chart
		name="women-to-men-trend"
		data={data.gender_trend}
		label="Women's accounts and account holders per adult woman over men's per adult man at commercial banks, median of the countries reporting"
		option={seriesChart(data.gender_trend, {
			kind: 'line',
			fmt: 'num2',
			yName: 'women per man (1 = parity)',
			marks: [{ value: 1, label: 'parity' }]
		})}
	/>
</div>
<p>
	By country the range is wide: in South Sudan, Togo and Guinea women hold about a third as many deposit accounts
	per head as men; in {atParity} of the {data.gender.rows.length} they hold as many or more.
</p>
<div class="panel">
	<Chart
		name="women-to-men-by-country"
		data={data.gender}
		height={barsHeight(data.gender, 1)}
		label="Households' deposit accounts at commercial banks, per adult woman over per adult man, by country, latest value"
		option={barChart(data.gender, {
			fmt: 'num2',
			series: ['Deposit accounts'],
			marks: [{ value: 1, label: 'parity' }],
			xName: 'deposit accounts, women per man (1 = parity)'
		})}
	/>
</div>

<h2>6 · One country</h2>
<p>Pick a country: its branches and ATMs against the median country's, and its accounts and cards.</p>
<Dropdown label="Country" options={options(data.trend.index, 'country')} bind:value={country} />
<div class="panel">
	<Chart
		name="access-{country}"
		data={trend.table}
		label="{country}: commercial bank branches and ATMs per 100,000 adults, and the median country's"
		option={seriesChart(trend.table, {
			kind: 'line',
			fmt: 'num1',
			yName: 'per 100,000 adults',
			min: 0,
			series: ['ATMs', 'Branches', 'ATMs, median country', 'Branches, median country']
		})}
	/>
</div>
{#if hasAccounts}
	<div class="panel">
		<Chart
			name="accounts-{country}"
			data={trend.table}
			label="{country}: deposit accounts, debit cards, loan accounts and mobile money accounts per 1,000 adults"
			option={seriesChart(trend.table, {
				kind: 'line',
				fmt: 'num0',
				yName: 'per 1,000 adults',
				min: 0,
				series: ['Deposit accounts', 'Debit cards', 'Loan accounts', 'Mobile money accounts']
			})}
		/>
	</div>
{:else}
	<p class="note">{country} doesn't report accounts or cards per adult.</p>
{/if}

<h2>7 · The data behind it</h2>
<p>
	Every country with a recent value: its latest, from {kpi.last_year - 2} to {kpi.last_year}. Blank where it doesn't
	report the measure.
</p>
<div class="panel">
	<DataTable
		name="financial-access"
		table={data.countries_table}
		search
		rows={Infinity}
		columns={[
			{ key: 'country', label: 'Country' },
			{ key: 'latest_year', label: 'Latest year' },
			{ key: 'atms', label: 'ATMs / 100k adults', fmt: 'num1' },
			{ key: 'branches', label: 'Branches / 100k adults', fmt: 'num1' },
			{ key: 'deposit_accounts', label: 'Deposit accounts / 1k adults', fmt: 'num0' },
			{ key: 'loan_accounts', label: 'Loan accounts / 1k adults', fmt: 'num0' },
			{ key: 'deposits_gdp', label: 'Deposits (% GDP)', fmt: 'num1' },
			{ key: 'loans_gdp', label: 'Loans (% GDP)', fmt: 'num1' },
			{ key: 'mm_accounts', label: 'Mobile money accounts / 1k adults', fmt: 'num0' },
			{ key: 'mib_transactions', label: 'Mobile & internet banking transactions / 1k adults', fmt: 'num0' }
		]}
	/>
</div>
<p>
	How it's made: a Dagster job caches the IMF's dataset by date in S3, then runs a dbt project (<a
		href="https://github.com/stefanzhelev/data-lab/tree/main/dbt/models/imf-financial-access"
		>dbt/models/imf-financial-access</a
	>) into DuckDB (parquet in S3, a DuckDB catalog of views) that picks the comparable series, drops implausible values and writes three mart
	tables as parquet;
	<code>npm run sources</code> reads them and writes the small JSON files this page draws.
</p>

<style>
	.note {
		color: var(--muted);
		font-size: 0.9rem;
	}
</style>
