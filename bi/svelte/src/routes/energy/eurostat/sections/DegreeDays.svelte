<script>
	import BigValue from "#lib/BigValue.svelte";
	import { barChart, seriesChart } from "#lib/charts.js";
	import { objects } from "#lib/data.js";
	import ChartBlock from "./ChartBlock.svelte";
	import Datasets from "./Datasets.svelte";
	import Sources from "./Sources.svelte";
	/** @type {{data: Record<string, any>, datasets: import("#lib/data.js").Table}} */
	let { data, datasets } = $props();
	const kpi = $derived(objects(data.kpi)[0]);
</script>

<h2 id="degree-days">Degree days</h2>
<p>Winters are getting milder and summers hotter: the EU needs less heating and more cooling than in the 1980s.</p>
<Sources codes={["nrg_chdd_a", "nrg_chdd_m"]}>
	Degree days count how far daily temperatures fall below 15 °C (heating) or rise above 24 °C (cooling).
</Sources>

<div class="panel row">
	<BigValue
		title="EU heating degree days, last 10 years"
		value={kpi.hdd_recent}
		comparison={kpi.hdd_change}
		comparisonFmt="pct0"
		comparisonTitle="vs 1980s"
		downIsGood
	/>
	<BigValue
		title="Cooling degree days, last 10 years"
		value={kpi.cdd_recent}
		comparison={kpi.cdd_change}
		comparisonFmt="pct0"
		comparisonTitle="vs 1980s"
		downIsGood
	/>
</div>

<ChartBlock
	title="Heating since 1980"
	note="Heating degree days a year."
	name="heating-degree-days"
	data={data.eu}
	option={seriesChart(data.eu, { series: ["hdd"], names: { hdd: "Heating degree days" }, yName: "Heating degree days" })}
/>

<ChartBlock
	title="Cooling since 1980"
	note="Cooling degree days a year."
	name="cooling-degree-days"
	data={data.eu}
	option={seriesChart(data.eu, { kind: "bar", series: ["cdd"], names: { cdd: "Cooling degree days" }, yName: "Cooling degree days" })}
/>

<ChartBlock
	title="Monthly profile"
	note="Degree days by calendar month, the 1980s against the last ten years."
	name="degree-days-by-month"
	data={data.months}
	option={seriesChart(data.months, { yName: "Degree days" })}
/>

<ChartBlock
	title="Change by country"
	note="Change in degree days a year, last ten years against the 1980s."
	name="degree-days-change-by-country"
	data={data.change}
	option={barChart(data.change, { grouped: true, xName: "Change in degree days a year, last 10 years vs 1980s" })}
/>

<Datasets {datasets} page="degree-days" />
