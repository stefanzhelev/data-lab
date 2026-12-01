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

	let country = $state("Germany");
	const mix = useSplit(() => [`${DIR}/electricity/mix`, data.mix], () => ({ country }));
</script>

<h2 id="electricity">Electricity</h2>
<p>
	Close to half of the EU's electricity is now renewable. Wind is the largest renewable source, and solar is growing
	fastest.
</p>
<Sources codes={["nrg_cb_pem", "nrg_inf_epc", "nrg_inf_bt"]} />

<div class="panel row">
	<BigValue title="EU net generation, 12 months to {kpi.latest}" value={kpi.total} suffix=" TWh" />
	<BigValue title="Renewable share" value={kpi.renewable_share} fmt="pct1" />
	<BigValue title="Wind" value={kpi.wind_share} fmt="pct1" />
	<BigValue title="Solar" value={kpi.solar_share} fmt="pct1" />
</div>

<ChartBlock
	title="Generation by fuel"
	note="Net generation, TWh a month, since 2017, when the monthly breakdown by fuel starts. Solar peaks every summer; coal and gas fill the winters. EU coal is confidential for June to December 2024 and drawn as zero; Oil is in Other, to stay within eight colours."
	name="electricity-generation-by-fuel"
	data={data.generation}
	option={seriesChart(data.generation, { kind: "area", xType: "time", yName: "TWh per month", unit: " TWh" })}
/>

<ChartBlock
	title="Mix by country"
	note="Share of each fuel in net generation, full calendar years, %."
	name="electricity-mix-{country}"
	data={mix.table}
	option={seriesChart(mix.table, { kind: "area", yName: "Share of net generation (%)", max: 100, fmt: "num1", unit: "%" })}
>
	{#snippet controls()}
		<Dropdown label="Country" options={options(data.mix.index, "country")} bind:value={country} />
	{/snippet}
</ChartBlock>

<ChartBlock
	title="Installed capacity"
	note="Net maximum electrical capacity, GW. Solar overtook every other technology in the 2020s."
	name="electrical-capacity"
	data={data.capacity}
	option={seriesChart(data.capacity, { yName: "GW", unit: " GW" })}
/>

<ChartBlock
	title="Battery storage"
	note="Battery power capacity, latest year, MW."
	name="battery-storage"
	data={data.batteries}
	option={barChart(data.batteries, { xName: "Battery power capacity, latest year (MW)", unit: " MW" })}
/>

<Datasets {datasets} page="electricity-and-heat" />
