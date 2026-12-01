<script>
	import BigValue from "#lib/BigValue.svelte";
	import { barChart, seriesChart } from "#lib/charts.js";
	import { objects } from "#lib/data.js";
	import ChartBlock from "./ChartBlock.svelte";
	import Datasets from "./Datasets.svelte";
	import Sources from "./Sources.svelte";
	import Dropdown from "#lib/Dropdown.svelte";
	import { options } from "#lib/data.js";
	import { useSplit } from "#lib/split.svelte.js";
	import { DIR } from "./eurostat.js";
	/** @type {{data: Record<string, any>, datasets: import("#lib/data.js").Table}} */
	let { data, datasets } = $props();
	const kpi = $derived(objects(data.kpi)[0]);

	let country = $state("Poland");
	const mix = useSplit(() => [`${DIR}/balances/mix`, data.mix], () => ({ country }));
</script>

<h2 id="balances">Balances</h2>
<p>
	The EU still runs mostly on fossil fuels: oil, gas and coal supply about two thirds of its energy. Coal use has
	fallen by more than two thirds since 1990, while renewables have almost quadrupled.
</p>
<Sources codes={["nrg_bal_s", "nrg_ind_ffgae"]} />

<div class="panel row">
	<BigValue title="EU gross available energy, {kpi.year}" value={kpi.gae} suffix=" Mtoe" />
	<BigValue title="Final energy consumption" value={kpi.fec} suffix=" Mtoe" />
	<BigValue title="Fossil share of supply" value={kpi.fossil_share} fmt="pct1" />
	<BigValue title="Renewable share of supply" value={kpi.renewable_share} fmt="pct1" />
</div>

<ChartBlock
	title="Supply by fuel"
	note="Gross available energy (production, net imports and stock changes), Mtoe."
	name="supply-by-fuel"
	data={data.supply}
	option={seriesChart(data.supply, { kind: "area", yName: "Mtoe", unit: " Mtoe" })}
/>

<ChartBlock
	title="Use by sector"
	note="Final energy consumption, Mtoe. Industry uses about a third less than in 1990; transport and services use more."
	name="use-by-sector"
	data={data.sectors}
	option={seriesChart(data.sectors, { yName: "Mtoe", unit: " Mtoe" })}
/>

<ChartBlock
	title="Supply mix by country"
	note="Share of each fuel in gross available energy, %."
	name="supply-mix-{country}"
	data={mix.table}
	option={seriesChart(mix.table, { kind: "area", yName: "Share of gross available energy (%)", max: 100, fmt: "num1", unit: "%" })}
>
	{#snippet controls()}
		<Dropdown label="Country" options={options(data.mix.index, "country")} bind:value={country} />
	{/snippet}
</ChartBlock>

<ChartBlock
	title="Fossil share by country"
	note="Fossil fuels as a share of gross available energy, latest year, %."
	name="fossil-share-by-country"
	data={data.fossil}
	option={barChart(data.fossil, { fmt: "num1", unit: "%", xName: "Fossil fuels, share of gross available energy (%)" })}
/>

<Datasets {datasets} page="energy-balances" />
