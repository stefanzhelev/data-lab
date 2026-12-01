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

	let country = $state("Bulgaria");
	const compare = useSplit(() => [`${DIR}/efficiency/intensity_compare`, data.intensity_compare], () => ({ country }));
</script>

<h2 id="efficiency">Efficiency</h2>
<p>
	EU energy consumption is falling, but not yet fast enough: primary consumption is about 200 Mtoe, and final
	consumption about 140 Mtoe, above the 2030 targets.
</p>
<Sources codes={["nrg_ind_eff", "nrg_ind_ei"]} />

<div class="panel row">
	<BigValue title="EU primary energy, {kpi.year}" value={kpi.pec} suffix=" Mtoe" />
	<BigValue title="Above the 2030 target" value={kpi.pec_gap} suffix=" Mtoe" />
	<BigValue title="Final energy" value={kpi.fec} suffix=" Mtoe" />
	<BigValue title="Above the 2030 target" value={kpi.fec_gap} suffix=" Mtoe" />
</div>

<ChartBlock
	title="Against the 2030 targets"
	note="Primary and final energy consumption as defined by the Energy Efficiency Directive, Mtoe. Dashed lines mark the 2030 targets."
	name="consumption-against-targets"
	data={data.eu}
	option={seriesChart(data.eu, {
		yName: "Mtoe",
		unit: " Mtoe",
		min: 0,
		marks: [
			{ value: kpi.pec_target, label: "Primary target 2030" },
			{ value: kpi.fec_target, label: "Final target 2030" }
		]
	})}
/>

<ChartBlock
	title="Intensity by country"
	note="Gross available energy per 1,000 PPS of GDP, latest year. Lower means more output per unit of energy."
	name="energy-intensity-by-country"
	data={data.intensity}
	option={barChart(data.intensity, { xName: "kgoe per 1,000 PPS of GDP", unit: " kgoe" })}
/>

<ChartBlock
	title="Intensity over time"
	note="Energy intensity against the EU, kgoe per 1,000 PPS of GDP."
	name="energy-intensity-{country}"
	data={compare.table}
	option={seriesChart(compare.table, { yName: "kgoe per 1,000 PPS of GDP", unit: " kgoe", names: { value: country, eu: "EU-27" } })}
>
	{#snippet controls()}
		<Dropdown label="Country" options={options(data.intensity_compare.index, "country")} bind:value={country} />
	{/snippet}
</ChartBlock>

<Datasets {datasets} page="energy-efficiency" />
