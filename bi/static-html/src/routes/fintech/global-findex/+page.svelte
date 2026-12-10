<script>
	import PageTitle from '#lib/PageTitle.svelte';
	// Who has an account, and how adults pay, save, borrow and cope, from the World Bank's Global Findex
	// Database 2025 (surveys of ~140 economies in 2011, 2014, 2017, 2021 and 2024). The dbt models in
	// dbt/models/world-bank-findex/ build the marts; the SQL for each chart is in
	// sources/world-bank-findex/; this page only draws the JSON.
	import BigValue from '#lib/BigValue.svelte';
	import Chart from '#lib/Chart.svelte';
	import { barChart, seriesChart } from '#lib/charts.js';
	import { objects, options } from '#lib/data.js';
	import DataTable from '#lib/DataTable.svelte';
	import Dropdown from '#lib/Dropdown.svelte';
	import { useSplit } from '#lib/split.svelte.js';
	import { _DEFAULT_COUNTRY, _DEFAULT_MEASURE, _DEFAULT_SPLIT, _DIR } from './+page.js';

	/** @type {import('./$types').PageProps} */
	let { data } = $props();

	const kpi = $derived(objects(data.kpi)[0]);
	/** A share in percent, rounded, for the text. @param {number} v */
	const pct = (v) => `${Math.round(v)}%`;

	/**
	 * A horizontal bar chart's height for its number of categories, so every label shows.
	 * @param {import('#lib/data.js').Table} t
	 * @param {number} bars bars per category
	 */
	const barsHeight = (t, bars) => 90 + t.rows.length * (8 + 9 * bars);

	// the gaps in developing economies in the latest round, but the gender one: their range, for the text
	const otherGaps = $derived(data.gaps_trend.rows[data.gaps_trend.rows.length - 1].slice(1, -1));
	// the region that gained most account ownership from the first round to the last
	const topGainer = $derived(
		data.accounts_trend.columns.slice(2).map((name, i) => {
			const rows = data.accounts_trend.rows;
			return { name, gain: rows[rows.length - 1][i + 2] - rows[0][i + 2] };
		})
			.sort((a, b) => b.gain - a.gain)[0]
	);
	// where mobile money accounts outnumber bank accounts, among the 25 with the most mobile money
	const mmAhead = $derived(data.mobile_money.rows.filter((r) => r[1] > r[2]).length);

	let gapSplit = $state(_DEFAULT_SPLIT);
	const gapByCountry = useSplit(() => [`${_DIR}/gap_by_country`, data.gapByCountry], () => ({ split: gapSplit }));
	const gapGroups = $derived(objects(data.gap_options).find((o) => o.split === gapSplit));

	let measure = $state(_DEFAULT_MEASURE);
	const ranking = useSplit(() => [`${_DIR}/ranking`, data.ranking], () => ({ measure }));
	const measureCountries = $derived(Object.fromEntries(data.indicator_options.rows));

	let country = $state(_DEFAULT_COUNTRY);
	const trend = useSplit(() => [`${_DIR}/country_trend`, data.trend], () => ({ country }));
	const gaps = useSplit(() => [`${_DIR}/country_gaps`, data.gaps], () => ({ country }));
	// two countries publish no splits: no file, so don't show the last country's
	const hasGaps = $derived(options(data.gaps.index, 'country').includes(country));
</script>

<PageTitle />
<p>
	<strong>Who has an account, and what do they do with it?</strong> Every three years or so the World Bank
	asks about 1,000 adults in each of some 140 economies whether they have an account at a bank or with mobile
	money, how they pay and get paid, save, borrow, and whether they could find money in an emergency: the
	<a href="https://www.worldbank.org/en/publication/globalfindex">Global Findex Database</a>, {kpi.countries_ever}
	countries surveyed from {kpi.first_wave} to {kpi.last_wave}. Source: World Bank, The Global Findex Database
	2025.
</p>

<div class="panel row">
	<BigValue
		title="Adults with an account, world, {kpi.last_wave}"
		value={kpi.account}
		fmt="num0"
		suffix="%"
		comparison={kpi.account - kpi.account_first}
		comparisonFmt="num0"
		comparisonTitle="points since {kpi.first_wave}"
	/>
	<BigValue title="Adults without one" value={kpi.unbanked / 1e9} fmt="num2" suffix=" bn" />
	<BigValue
		title="Mobile money account, Sub-Saharan Africa"
		value={kpi.mm_ssa}
		fmt="num0"
		suffix="%"
		comparison={kpi.mm_ssa - kpi.mm_ssa_first}
		comparisonFmt="num0"
		comparisonTitle="points since {kpi.mm_first_wave}"
	/>
	<BigValue
		title="Made or received a digital payment, developing economies"
		value={kpi.digital_lmy}
		fmt="num0"
		suffix="%"
		comparison={kpi.digital_lmy - kpi.digital_lmy_first}
		comparisonFmt="num0"
		comparisonTitle="points since {kpi.mm_first_wave}"
	/>
	<BigValue
		title="Gap between men and women, developing economies"
		value={kpi.gender_gap}
		fmt="num1"
		suffix=" pts"
		comparison={kpi.gender_gap - kpi.gender_gap_first}
		comparisonFmt="num1"
		comparisonTitle="since {kpi.first_wave}"
		downIsGood
	/>
</div>

<p class="note">
	Shares of adults (15 and over). An account is one at a bank or similar financial institution, or a mobile
	money account used in the past year. The adults without one are summed over the {kpi.countries} countries surveyed
	in {kpi.last_wave}, from each one's share and adult population. The 2021 round was surveyed in 2022 in 16
	countries (covid); they count as 2021 here. In {kpi.last_wave} high-income economies answered a shorter
	questionnaire, so payments, saving, borrowing and emergency funds are shown for developing economies only.
</p>

<h2>1 · Four in five adults have an account</h2>
<p>
	In {kpi.first_wave} half the world's adults had an account; in {kpi.last_wave}, {pct(kpi.account)} did. In
	high-income economies almost everyone does ({pct(kpi.account_hic)}); in developing economies {pct(kpi.account_lmy)},
	in low-income ones {pct(kpi.account_lic)}. {topGainer.name} gained the most, {Math.round(topGainer.gain)} percentage
	points.
</p>
<div class="panel">
	<Chart
		name="account-ownership"
		data={data.accounts_trend}
		label="Adults with an account (%), by region, {kpi.first_wave}-{kpi.last_wave}"
		option={seriesChart(data.accounts_trend, { kind: 'line', fmt: 'num0', unit: '%', yName: '% of adults', min: 0, max: 100 })}
	/>
</div>

<h2>2 · Mobile money</h2>
<p>
	Much of the growth in Sub-Saharan Africa came by phone: {pct(kpi.mm_ssa)} of adults there had a mobile money
	account in {kpi.last_wave}, against {pct(kpi.mm_ssa_first)} in {kpi.mm_first_wave}. Latin America followed after
	2017. Worldwide it is still {pct(kpi.mm_world)}.
</p>
<div class="panel">
	<Chart
		name="mobile-money-accounts"
		data={data.mobile_money_trend}
		label="Adults with a mobile money account (%), {kpi.mm_first_wave}-{kpi.last_wave}"
		option={seriesChart(data.mobile_money_trend, { kind: 'line', fmt: 'num0', unit: '%', yName: '% of adults', min: 0 })}
	/>
</div>
<p>
	In {mmAhead} of the 25 countries where mobile money is most common, more adults have it than have an account at
	a bank or similar institution; many have both.
</p>
<div class="panel">
	<Chart
		name="mobile-money-vs-banks"
		data={data.mobile_money}
		height={barsHeight(data.mobile_money, 2)}
		label="The 25 countries with the most adults with a mobile money account, and those with a bank or similar account (%), {kpi.last_wave}"
		option={barChart(data.mobile_money, { grouped: true, fmt: 'num0', unit: '%', xName: '% of adults', max: 100 })}
	/>
</div>

<h2>3 · Who is left out</h2>
<p>
	In developing economies, adults with less schooling, out of the labour force, poorer or younger are less likely
	to have an account, by {Math.round(Math.min(...otherGaps))} to {Math.round(Math.max(...otherGaps))} percentage points.
	The gap between men and women is narrower and shrinking: {kpi.gender_gap_first.toFixed(1)} points in {kpi.first_wave},
	{kpi.gender_gap.toFixed(1)} in {kpi.last_wave}.
</p>
<div class="panel">
	<Chart
		name="account-gaps"
		data={data.gaps_trend}
		label="Account ownership gaps in developing economies, percentage points (the better-served group's share minus the other's)"
		option={seriesChart(data.gaps_trend, { kind: 'line', fmt: 'num0', unit: ' pts', yName: 'percentage points', min: 0 })}
	/>
</div>
<p>Pick a split: the 30 countries where the gap was widest in {kpi.last_wave}.</p>
<Dropdown label="Groups" options={data.gap_options.rows.map((r) => r[0])} bind:value={gapSplit} />
<div class="panel">
	<Chart
		name="account-gap-{gapSplit}"
		data={gapByCountry.table}
		height={barsHeight(gapByCountry.table, 2)}
		label="Adults with an account (%): {gapGroups?.better_served} and {gapGroups?.other?.toLowerCase()}, the 30 widest gaps, {kpi.last_wave}"
		option={barChart(gapByCountry.table, {
			grouped: true,
			fmt: 'num0',
			unit: '%',
			xName: '% with an account',
			max: 100,
			names: { better_served: gapGroups?.better_served ?? '', other: gapGroups?.other ?? '' }
		})}
	/>
</div>

<h2>4 · Paying and getting paid</h2>
<p>
	{pct(kpi.digital_lmy)} of adults in developing economies made or received a digital payment in {kpi.last_wave}, up from
	{pct(kpi.digital_lmy_first)} in {kpi.mm_first_wave}; {pct(kpi.merchant_lmy)} paid a shop or an online merchant digitally.
	Wages and government payments are still mostly cash: only {pct(kpi.wages_lmy)} and {pct(kpi.gov_lmy)} of adults
	received them into an account.
</p>
<div class="panel">
	<Chart
		name="digital-payments"
		data={data.digital_trend}
		label="Adults in developing economies who made or received a digital payment (%)"
		option={seriesChart(data.digital_trend, { kind: 'line', fmt: 'num0', unit: '%', yName: '% of adults', min: 0 })}
	/>
</div>
<div class="panel">
	<Chart
		name="payments-by-region"
		data={data.payments_by_region}
		height={barsHeight(data.payments_by_region, 3)}
		label="Digital payments by developing region (% of adults), {kpi.last_wave}"
		option={barChart(data.payments_by_region, { grouped: true, fmt: 'num0', unit: '%', xName: '% of adults', max: 100 })}
	/>
</div>

<h2>5 · Saving, borrowing and emergencies</h2>
<p>
	Could you come up with a twentieth of your country's yearly income per person within 30 days? In developing
	economies {pct(kpi.emergency_hard_lmy)} of adults said it would be very difficult or impossible
	({pct(kpi.emergency_none_lmy)} impossible); in low- and lower-middle-income economies about half said very difficult.
</p>
<div class="panel">
	<Chart
		name="emergency-funds"
		data={data.emergency}
		height={barsHeight(data.emergency, 1) + 30}
		label="Coming up with emergency funds in 30 days, developing economies by income group (% of adults), {kpi.last_wave}"
		option={barChart(data.emergency, { fmt: 'num0', unit: '%', xName: '% of adults', max: 100 })}
	/>
</div>
<p>
	{pct(kpi.save_lmy)} saved some money and {pct(kpi.save_account_lmy)} saved it in an account. {pct(kpi.borrow_lmy)}
	borrowed, but family and friends ({pct(kpi.borrow_family_lmy)}) still lend more than banks, cards and mobile money
	({pct(kpi.borrow_formal_lmy)}), except in upper-middle-income economies.
</p>
<div class="panel">
	<Chart
		name="saving-and-borrowing"
		data={data.save_borrow}
		height={barsHeight(data.save_borrow, 4)}
		label="How adults in developing economies save and borrow, by income group (% of adults), {kpi.last_wave}"
		option={barChart(data.save_borrow, { grouped: true, fmt: 'num0', unit: '%', xName: '% of adults' })}
	/>
</div>

<h2>6 · Phones and the internet</h2>
<p>
	New in the 2025 edition: phones and the internet. {pct(kpi.phone)} of the world's adults own a mobile phone, but
	in developing economies only {pct(kpi.smartphone_lmy)} use a smartphone as their main one (low-income economies:
	{pct(kpi.smartphone_lic)}), and {pct(kpi.internet_lmy)} used the internet in the past three months. In Sub-Saharan
	Africa and South Asia many phone owners still have no smartphone.
</p>
<div class="panel">
	<Chart
		name="phones-and-internet"
		data={data.connectivity}
		height={barsHeight(data.connectivity, 4)}
		label="Phones, the internet and accounts by region (% of adults), {kpi.last_wave}"
		option={barChart(data.connectivity, { grouped: true, fmt: 'num0', unit: '%', xName: '% of adults', max: 100 })}
	/>
</div>

<h2>7 · How countries compare</h2>
<p>Pick a measure: the 30 countries with the highest share of adults in {kpi.last_wave}.</p>
<Dropdown label="Measure" options={data.indicator_options.rows.map((r) => r[0])} bind:value={measure} />
<div class="panel">
	<Chart
		name="ranking-{measure}"
		data={ranking.table}
		height={barsHeight(ranking.table, 1)}
		label="Top 30 countries: {measure} (% of adults), {kpi.last_wave} ({measureCountries[measure]} countries asked)"
		option={barChart(ranking.table, { fmt: 'num0', unit: '%', xName: '% of adults', max: 100 })}
	/>
</div>

<h2>8 · One country</h2>
<p>Pick a country: its accounts, payments, saving and borrowing in each round, and who has an account.</p>
<Dropdown label="Country" options={options(data.trend.index, 'country')} bind:value={country} />
<div class="panel">
	<Chart
		name="findex-{country}"
		data={trend.table}
		label="{country}: adults with an account, payments, saving and borrowing (%), and its region's account share"
		option={seriesChart(trend.table, { kind: 'line', fmt: 'num0', unit: '%', yName: '% of adults', min: 0, max: 100 })}
	/>
</div>
{#if hasGaps}
	<div class="panel">
		<Chart
			name="findex-gaps-{country}"
			data={gaps.table}
			height={barsHeight(gaps.table, 2)}
			label="{country}: adults with an account in each group (%), latest round"
			option={barChart(gaps.table, { grouped: true, fmt: 'num0', unit: '%', xName: '% with an account', max: 100 })}
		/>
	</div>
{:else}
	<p class="note">{country} publishes no figures by group.</p>
{/if}

<h2>9 · The data behind it</h2>
<p>
	Every country surveyed in {kpi.last_wave}, in % of adults. Blank where the question wasn't asked (high-income economies
	had a shorter questionnaire).
</p>
<div class="panel">
	<DataTable
		name="global-findex"
		table={data.countries_table}
		search
		rows={Infinity}
		columns={[
			{ key: 'country', label: 'Country' },
			{ key: 'region', label: 'Region' },
			{ key: 'income_group', label: 'Income group' },
			{ key: 'account', label: 'Account', fmt: 'num1' },
			{ key: 'fi_account', label: 'Bank or similar', fmt: 'num1' },
			{ key: 'mobile_money', label: 'Mobile money', fmt: 'num1' },
			{ key: 'digital_payment', label: 'Digital payment', fmt: 'num1' },
			{ key: 'saved_account', label: 'Saved in an account', fmt: 'num1' },
			{ key: 'borrowed_formal', label: 'Borrowed formally', fmt: 'num1' },
			{ key: 'phone', label: 'Owns a phone', fmt: 'num1' },
			{ key: 'internet', label: 'Used the internet', fmt: 'num1' }
		]}
	/>
</div>
<p>
	How it's made: a Dagster job caches the World Bank's files by date in S3, then runs a dbt project (<a
		href="https://github.com/stefanzhelev/data-lab/tree/main/dbt/models/world-bank-findex">dbt/models/world-bank-findex</a
	>) into DuckDB (parquet in S3, a DuckDB catalog of views) that unpivots the ~430 columns, picks 30 headline measures and writes two mart
	tables as parquet;
	<code>npm run sources</code> reads them and writes the small JSON files this page draws.
</p>

<style>
	.note {
		color: var(--muted);
		font-size: 0.9rem;
	}
</style>
