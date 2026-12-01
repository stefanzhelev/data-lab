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

	let country = $state("Sweden");
	const compare = useSplit(() => [`${DIR}/renewables/compare`, data.compare], () => ({ country }));
</script>

<h2 id="renewable-share">Renewable share</h2>
<p>
	A quarter of the energy the EU consumes now comes from renewable sources, against a 2030 target of 42.5%. Electricity
	is close to half renewable; transport is only about a tenth.
</p>
<Sources codes={["nrg_ind_ren"]} />

<div class="panel row">
	<BigValue title="EU renewable share, {kpi.year}" value={kpi.overall} fmt="pct1" />
	<BigValue title="Electricity" value={kpi.electricity} fmt="pct1" />
	<BigValue title="Heating and cooling" value={kpi.heating} fmt="pct1" />
	<BigValue title="Transport" value={kpi.transport} fmt="pct1" />
</div>

<ChartBlock
	title="By sector"
	note="Renewable share of gross final energy consumption, %. The line marks the 2030 target for the overall share."
	name="renewable-share-by-sector"
	data={data.eu}
	option={seriesChart(data.eu, { yName: "Share (%)", fmt: "num1", unit: "%", marks: [{ value: 42.5, label: "2030 target (overall)" }] })}
/>

<ChartBlock
	title="By country"
	note="Overall renewable share, latest year, %."
	name="renewable-share-by-country"
	data={data.latest}
	option={barChart(data.latest, { fmt: "num1", unit: "%", xName: "Overall renewable share (%)" })}
/>

<ChartBlock
	title="Sectors by country"
	note="Renewable share by sector, %."
	name="renewable-share-{country}"
	data={compare.table}
	option={seriesChart(compare.table, { yName: "Share (%)", fmt: "num1", unit: "%" })}
>
	{#snippet controls()}
		<Dropdown label="Country" options={options(data.compare.index, "country")} bind:value={country} />
	{/snippet}
</ChartBlock>

<Datasets {datasets} page="renewable-energy-share" />
