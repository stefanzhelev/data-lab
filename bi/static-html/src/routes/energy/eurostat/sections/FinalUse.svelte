<script>
	import BigValue from "#lib/BigValue.svelte";
	import { barChart, seriesChart } from "#lib/charts.js";
	import { objects } from "#lib/data.js";
	import ChartBlock from "./ChartBlock.svelte";
	import Datasets from "./Datasets.svelte";
	import Sources from "./Sources.svelte";
	import ButtonGroup from "#lib/ButtonGroup.svelte";
	import Dropdown from "#lib/Dropdown.svelte";
	import { options } from "#lib/data.js";
	import { useSplit } from "#lib/split.svelte.js";
	import { DIR } from "./eurostat.js";
	/** @type {{data: Record<string, any>, datasets: import("#lib/data.js").Table}} */
	let { data, datasets } = $props();
	const kpi = $derived(objects(data.kpi)[0]);

	const SECTORS = ["All sectors", "Industry", "Transport", "Households", "Services"];
	let sector = $state("All sectors");
	let country = $state("EU-27");
	const mix = useSplit(() => [`${DIR}/final-use/mix`, data.mix], () => ({ country, sector }));
</script>

<h2 id="final-use">Final use</h2>
<p>
	Fossil fuels still dominate final energy use: oil runs transport and gas heats many homes. Electricity supplies almost
	a quarter of the total.
</p>
<Sources codes={["nrg_ind_fecf", "nrg_d_hhq"]} />

<div class="panel row">
	<BigValue title="Electricity share of EU final use, {kpi.year}" value={kpi.electricity} fmt="pct1" />
	<BigValue title="Oil share in transport" value={kpi.transport_oil} fmt="pct1" />
	<BigValue title="Gas share in households" value={kpi.household_gas} fmt="pct1" />
</div>

<ChartBlock
	title="Fuel mix by sector"
	note="Share of each fuel in final energy consumption, %. Pick a sector and a country."
	name="final-use-mix-{country}-{sector}"
	data={mix.table}
	option={seriesChart(mix.table, { kind: "area", yName: "Share of final energy consumption (%)", max: 100, fmt: "num1", unit: "%" })}
>
	{#snippet controls()}
		<ButtonGroup label="Sector" options={SECTORS} bind:value={sector} />
		<Dropdown label="Country" options={options(data.mix.index, "country")} bind:value={country} />
	{/snippet}
</ChartBlock>

<ChartBlock
	title="Household end uses"
	note="Household final energy consumption by end use, PJ, since 2015 (earlier EU totals are incomplete). Space heating is over 60% of it."
	name="household-end-uses"
	data={data.end_use}
	option={seriesChart(data.end_use, { kind: "area", yName: "PJ", unit: " PJ" })}
/>

<ChartBlock
	title="Home heating by country"
	note="Fuels used for household space heating, latest year, %."
	name="home-heating-by-country"
	data={data.heating}
	option={barChart(data.heating, { xName: "Share of household space heating (%)", max: 100, fmt: "num0", unit: "%" })}
/>

<Datasets {datasets} page="final-energy-consumption" />
