<script>
	import PageTitle from '#lib/PageTitle.svelte';
	// How people pay in the CPMI's 26 member countries and the euro area, 2012 to the latest year: the
	// BIS's comparative tables of payment statistics (the "Red Book"). The dbt models in
	// dbt/models/bis-cpmi-payments/ build the marts; the SQL for each chart is in
	// sources/bis-cpmi-payments/; this page only draws the JSON.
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
	/** A share in percent, rounded, for the text. @param {number} v */
	const pct = (v) => `${Math.round(v)}%`;
	/** A share in percent with one decimal, for the text. @param {number} v */
	const pct1 = (v) => `${v.toFixed(1)}%`;

	/**
	 * A horizontal bar chart's height for its number of categories, so every label shows.
	 * @param {import('#lib/data.js').Table} t
	 * @param {number} bars bars per category
	 */
	const barsHeight = (t, bars) => 90 + t.rows.length * (8 + 9 * bars);

	let country = $state(_DEFAULT_COUNTRY);
	const mix = useSplit(() => [`${_DIR}/country_mix`, data.mix], () => ({ country }));
	const trend = useSplit(() => [`${_DIR}/country_trend`, data.trend], () => ({ country }));
	// Hong Kong publishes payments per inhabitant but no shares by instrument: no file, so don't show
	// the last country's
	const hasMix = $derived(options(data.mix.index, 'country').includes(country));

	// card payments per cash withdrawal, by country, for the text
	const cardsPerWithdrawal = $derived(data.cards_vs_cash.rows.map((r) => ({ country: r[0], ratio: r[1] / r[2] })));
	const fewest = $derived(cardsPerWithdrawal.reduce((a, b) => (b.ratio < a.ratio ? b : a)));
</script>

<PageTitle />
<p>
	<strong>How do people pay?</strong> Each year the central banks of the BIS's Committee on Payments and Market
	Infrastructures (CPMI) report how many payments their countries made by card, credit transfer, direct debit, cheque
	and fast payment systems, and how much cash is in circulation: the
	<a href="https://data.bis.org/topics/CPMI_CT">CPMI payment statistics</a>, made comparable across 26 countries and
	the euro area from {kpi.first_year} to {kpi.last_year}. Source: BIS, CPMI comparative tables.
</p>

<div class="panel row">
	<BigValue
		title="Cashless payments per person, median country, {kpi.last_year}"
		value={kpi.median_pc}
		fmt="num0"
		comparison={kpi.median_pc - kpi.median_pc_first}
		comparisonFmt="num0"
		comparisonTitle="since {kpi.first_year}"
	/>
	<BigValue title="Most: {kpi.top_pc_country}" value={kpi.top_pc} fmt="num0" suffix=" a year" />
	<BigValue title="India, fast payments' share of all cashless payments" value={kpi.in_fast} fmt="num0" suffix="%" />
	<BigValue
		title="Cash in circulation, euro area"
		value={kpi.xm_cash}
		fmt="num1"
		suffix="% of GDP"
		comparison={kpi.xm_cash - kpi.xm_cash_first}
		comparisonFmt="num1"
		comparisonTitle="points since {kpi.first_year}"
	/>
	<BigValue
		title="Cheques, United States"
		value={kpi.us_chq}
		fmt="num1"
		suffix="% of payments"
		comparison={kpi.us_chq - kpi.us_chq_first}
		comparisonFmt="num1"
		comparisonTitle="points since {kpi.first_year}"
		downIsGood
	/>
</div>

<p class="note">
	Cashless payments are payments made without cash: credit transfers, direct debits, cheques, card and e-money payments
	and others, counted by the country of the payer. Fast payments are credit transfers settled within seconds, at any
	hour (India's UPI, Brazil's Pix). Shares are of the number of payments, not their value. Cash is the banknotes and
	coins in circulation. {kpi.countries} countries report all their cashless payments for {kpi.last_year}; the Netherlands and Hong Kong
	report only some of them, Russia
	stopped after 2023, and the euro area publishes cash but not payments (its six members here publish theirs).
	Three of the BIS's totals are below the sum of their own instruments: France's number of payments in 2020, and the
	United Kingdom's value in 2014 and 2015. Here they are that sum, with the shares, per-person figures and growth
	computed from them.
</p>

<h2>1 · Nearly four times as many payments per person</h2>
<p>
	In the median country a person made {Math.round(kpi.median_pc_first)} cashless payments in {kpi.first_year} and
	{Math.round(kpi.median_pc)} in {kpi.last_year}, more than one a day. {kpi.top_pc_country} leads with
	{Math.round(kpi.top_pc)}. The fastest growth came from far behind: India went from {Math.round(kpi.in_pc_first)} payments
	per person to {Math.round(kpi.in_pc)}, and Brazil from {Math.round(kpi.br_pc_2019)} in 2019 to {Math.round(kpi.br_pc)}.
</p>
<div class="panel">
	<Chart
		name="cashless-payments-per-person"
		data={data.per_person}
		height={barsHeight(data.per_person, 2)}
		label="Cashless payments per inhabitant, {kpi.first_year} and {kpi.last_year}"
		option={barChart(data.per_person, {
			grouped: true,
			fmt: 'num0',
			unit: ' a year',
			xName: 'payments per person a year',
			names: { first_year: String(kpi.first_year), last_year: String(kpi.last_year) }
		})}
	/>
</div>
<div class="panel">
	<Chart
		name="cashless-payments-fastest-growth"
		data={data.per_person_trend}
		label="Cashless payments per inhabitant: the six countries that grew fastest, {kpi.first_year}-{kpi.last_year}"
		option={seriesChart(data.per_person_trend, { kind: 'line', fmt: 'num0', unit: ' a year', yName: 'payments per person', min: 0 })}
	/>
</div>

<h2>2 · Fast payments</h2>
<p>
	Much of that growth came from fast payment systems. In India {pct(kpi.in_fast)} of all cashless payments were fast
	payments in {kpi.last_year}, in Argentina {pct(kpi.ar_fast)}, in Brazil {pct(kpi.br_fast)} and in Mexico
	{pct(kpi.mx_fast)}. {kpi.fast_countries} economies report them.
</p>
<div class="panel">
	<Chart
		name="fast-payments-share"
		data={data.fast_trend}
		label="Fast payments, % of the number of cashless payments: the eight countries with the highest share in {kpi.last_year}"
		option={seriesChart(data.fast_trend, { kind: 'line', fmt: 'num0', unit: '%', yName: '% of cashless payments', min: 0 })}
	/>
</div>

<h2>3 · Cards or transfers</h2>
<p>
	In most countries cards are how people pay: card and e-money payments were {pct(kpi.median_card)} of the cashless
	payments of the median country in {kpi.last_year}. Where fast payments took off, credit transfers lead instead (in India
	cards are {pct(kpi.in_card)}). By value it is the other way round: in the median country credit transfers move
	{pct(kpi.median_ct_value)} of the money, since businesses and governments pay large sums with them.
</p>
<div class="panel">
	<Chart
		name="payment-instruments"
		data={data.instrument_mix}
		height={barsHeight(data.instrument_mix, 1)}
		label="How cashless payments were made, % of their number, {kpi.last_year}"
		option={barChart(data.instrument_mix, { fmt: 'num0', unit: '%', xName: '% of cashless payments', max: 100 })}
	/>
</div>
<p class="note">
	Japan doesn't report the number of credit card payments, so its cards and e-money share is debit cards and e-money
	only.
</p>
<p>
	Card payments outnumber cash withdrawals in every country that publishes both, by more than ten to one in
	{cardsPerWithdrawal.filter((c) => c.ratio > 10).length} of {cardsPerWithdrawal.length}; the fewest are in {fewest.country},
	{Math.round(fewest.ratio)} card payments for every withdrawal.
</p>
<div class="panel">
	<Chart
		name="card-payments-and-cash-withdrawals"
		data={data.cards_vs_cash}
		height={barsHeight(data.cards_vs_cash, 2)}
		label="Card and e-money payments and cash withdrawals per inhabitant, {kpi.last_year}"
		option={barChart(data.cards_vs_cash, { grouped: true, fmt: 'num0', unit: ' a year', xName: 'per person a year' })}
	/>
</div>

<h2>4 · Cash hasn't gone away</h2>
<p>
	Paying by card doesn't mean holding less cash. Banknotes and coins in circulation were {pct1(kpi.xm_cash)} of GDP in the
	euro area in {kpi.last_year}, against {pct1(kpi.xm_cash_first)} in {kpi.first_year}, {pct1(kpi.us_cash)} in the United
	States ({pct1(kpi.us_cash_first)}) and {pct1(kpi.jp_cash)} in Japan. In {kpi.cash_up} of the {kpi.cash_both} economies
	that publish it the share is higher than in {kpi.first_year}, and in 2020, when people kept cash to hand, it rose in
	nearly all of them. Sweden is the exception: {pct1(kpi.se_cash_first)} in {kpi.first_year}, {pct1(kpi.se_cash)} in
	{kpi.last_year}.
</p>
<div class="panel">
	<Chart
		name="cash-in-circulation"
		data={data.cash_ranking}
		height={barsHeight(data.cash_ranking, 1)}
		label="Banknotes and coins in circulation, % of GDP, {kpi.last_year}"
		option={barChart(data.cash_ranking, { fmt: 'num0', unit: '% of GDP', xName: '% of GDP', names: { cash_pct_gdp: 'Cash in circulation' } })}
	/>
</div>
<div class="panel">
	<Chart
		name="cash-in-circulation-trend"
		data={data.cash_trend}
		label="Banknotes and coins in circulation, % of GDP: the four economies with the most cash and the four with the least"
		option={seriesChart(data.cash_trend, { kind: 'line', fmt: 'num0', unit: '% of GDP', yName: '% of GDP', min: 0 })}
	/>
</div>

<h2>5 · The end of the cheque</h2>
<p>
	In {kpi.first_year} {pct(kpi.in_chq_first)} of India's cashless payments were cheques; in {kpi.last_year},
	{pct1(kpi.in_chq)}. The United States and France still write the most: {pct1(kpi.us_chq)} and {pct1(kpi.fr_chq)} of
	their payments, down from {pct(kpi.us_chq_first)} and {pct(kpi.fr_chq_first)}.
</p>
<div class="panel">
	<Chart
		name="cheques-share"
		data={data.cheques_trend}
		label="Cheques, % of the number of cashless payments: the six countries that used them most in {kpi.first_year}"
		option={seriesChart(data.cheques_trend, { kind: 'line', fmt: 'num0', unit: '%', yName: '% of cashless payments', min: 0 })}
	/>
</div>

<h2>6 · One country</h2>
<p>Pick a country: how its cashless payments were made each year, and how many a person made.</p>
<Dropdown label="Country" options={options(data.trend.index, 'country')} bind:value={country} />
{#if hasMix}
	<div class="panel">
		<Chart
			name="payment-instruments-{country}"
			data={mix.table}
			label="{country}: how cashless payments were made, % of their number"
			option={seriesChart(mix.table, { kind: 'area', fmt: 'num0', unit: '%', yName: '% of cashless payments', min: 0, max: 100 })}
		/>
	</div>
{:else}
	<p class="note">{country} publishes no shares by payment instrument.</p>
{/if}
<div class="panel">
	<Chart
		name="payments-per-person-{country}"
		data={trend.table}
		label="{country}: payments and cash withdrawals per inhabitant a year"
		option={seriesChart(trend.table, { kind: 'line', fmt: 'num0', unit: ' a year', yName: 'per person a year', min: 0 })}
	/>
</div>

<h2>7 · The data behind it</h2>
<p>Every economy in {kpi.last_year}. Blank where it doesn't publish a measure.</p>
<div class="panel">
	<DataTable
		name="cashless-payments"
		table={data.countries_table}
		search
		rows={Infinity}
		columns={[
			{ key: 'economy', label: 'Economy' },
			{ key: 'cashless_pc', label: 'Cashless payments per person', fmt: 'num0' },
			{ key: 'fast_share', label: 'Fast payments %', fmt: 'num1' },
			{ key: 'card_share', label: 'Cards and e-money %', fmt: 'num1' },
			{ key: 'credit_transfer_share', label: 'Credit transfers %', fmt: 'num1' },
			{ key: 'cheque_share', label: 'Cheques %', fmt: 'num2' },
			{ key: 'cash_gdp', label: 'Cash, % of GDP', fmt: 'num1' },
			{ key: 'cards_pc', label: 'Cards per person', fmt: 'num1' },
			{ key: 'atms_pm', label: 'ATMs per million', fmt: 'num0' },
			{ key: 'withdrawals_pc', label: 'Cash withdrawals per person', fmt: 'num1' }
		]}
	/>
</div>
<p>
	How it's made: a Dagster job caches the BIS's bulk downloads by date in S3, then runs a dbt project (<a
		href="https://github.com/stefanzhelev/data-lab/tree/main/dbt/models/bis-cpmi-payments">dbt/models/bis-cpmi-payments</a
	>) into DuckDB (parquet in S3, a DuckDB catalog of views) that types the comparative tables' ~300 series, scales them to plain units and
	writes three mart tables as parquet;
	<code>npm run sources</code> reads them and writes the small JSON files this page draws.
</p>

<style>
	.note {
		color: var(--muted);
		font-size: 0.9rem;
	}
</style>
