<script>
	import PageTitle from '#lib/PageTitle.svelte';
	// The EU energy report: the Evidence page (bi/evidence/pages/energy/eurostat/) in SvelteKit +
	// ECharts, in fourteen sections (sections/). Its SQL is in sources/eurostat/: the dbt marts of
	// dbt/models/eurostat-energy/ in tables/, shared views in connection.sql, and one folder of queries per section under
	// energy/eurostat/. This page only draws the JSON (+page.js loads it).
	import Balances from './sections/Balances.svelte';
	import Coal from './sections/Coal.svelte';
	import DegreeDays from './sections/DegreeDays.svelte';
	import Efficiency from './sections/Efficiency.svelte';
	import Electricity from './sections/Electricity.svelte';
	import FinalUse from './sections/FinalUse.svelte';
	import Gas from './sections/Gas.svelte';
	import Hydrogen from './sections/Hydrogen.svelte';
	import Imports from './sections/Imports.svelte';
	import Oil from './sections/Oil.svelte';
	import Prices from './sections/Prices.svelte';
	import Renewables from './sections/Renewables.svelte';
	import RenewablesWaste from './sections/RenewablesWaste.svelte';

	/** @type {import('./$types').PageProps} */
	let { data } = $props();
	const s = $derived(data.sections);
	const datasets = $derived(data.datasets);

	const CONTENTS = [
		['balances', 'Balances'],
		['renewable-share', 'Renewable share'],
		['efficiency', 'Efficiency'],
		['imports', 'Imports'],
		['oil', 'Oil'],
		['gas', 'Gas'],
		['electricity', 'Electricity'],
		['renewables-waste', 'Renewables & waste'],
		['coal', 'Coal'],
		['hydrogen', 'Hydrogen'],
		['final-use', 'Final use'],
		['power-prices', 'Power prices'],
		['gas-prices', 'Gas prices'],
		['degree-days', 'Degree days']
	];
</script>


<PageTitle />
<p>
	The EU's energy system in fourteen sections, from where energy comes from to what it costs, built on
	<a href="https://ec.europa.eu/eurostat/web/energy/database">Eurostat's energy database</a>. Figures are for the EU-27
	unless a chart says otherwise; the latest year differs between datasets. A Dagster job caches the Eurostat API's
	data by date and builds it with dbt (<a
		href="https://github.com/stefanzhelev/data-lab/tree/main/dbt/models/eurostat-energy">dbt/models/eurostat-energy</a
	>) into DuckDB with its data in S3, and every section ends with the full list of Eurostat datasets in its group.
</p>

<nav class="contents" aria-label="Sections">
	{#each CONTENTS as [id, label] (id)}<a href="#{id}">{label}</a>{/each}
</nav>

<Balances data={s.balances} {datasets} />
<Renewables data={s.renewables} {datasets} />
<Efficiency data={s.efficiency} {datasets} />
<Imports data={s.imports} {datasets} />
<Oil data={s.oil} {datasets} />
<Gas data={s.gas} {datasets} />
<Electricity data={s.electricity} {datasets} />
<RenewablesWaste data={s['renewables-waste']} {datasets} />
<Coal data={s.coal} {datasets} />
<Hydrogen data={s.hydrogen} {datasets} />
<FinalUse data={s['final-use']} {datasets} />
<Prices
	data={s['power-prices']}
	{datasets}
	section="power-prices"
	id="power-prices"
	title="Power prices"
	intro="Household electricity costs about 30% more than in 2020 and has barely fallen from its 2023 peak. Prices for businesses have eased more."
	codes={['nrg_pc_204', 'nrg_pc_205', 'nrg_pc_204_c']}
	note="Households are consumption band DC (2,500–4,999 kWh a year); businesses band IC (500–1,999 MWh a year)."
	componentsNote="Household price by component, latest year, EUR per kWh. Negative values are allowances, such as the 2022–23 price relief."
	page="electricity-prices"
/>
<Prices
	data={s['gas-prices']}
	{datasets}
	section="gas-prices"
	id="gas-prices"
	title="Gas prices"
	intro="Household gas costs about 70% more than in 2020. Prices for businesses doubled by late 2022 and have since fallen back by more than a quarter."
	codes={['nrg_pc_202', 'nrg_pc_203', 'nrg_pc_202_c']}
	note="Households are consumption band D2 (20–199 GJ a year); businesses band I3 (10,000–99,999 GJ a year). Prices are per kWh, gross calorific value."
	componentsNote="Household price by component, latest year, EUR per kWh. Negative values are allowances."
	page="gas-prices"
/>
<DegreeDays data={s['degree-days']} {datasets} />

<style>
	.contents {
		display: flex;
		flex-wrap: wrap;
		gap: 0.4rem 1rem;
		margin: 1rem 0 0.5rem;
		font-size: 0.925rem;
	}
	.contents a {
		color: var(--muted);
		text-decoration: none;
	}
	.contents a:hover {
		color: var(--accent);
	}
	/* hidden where the layout shows "On this page" (+layout.svelte) */
	@media (min-width: 75rem) {
		.contents {
			display: none;
		}
	}
</style>
