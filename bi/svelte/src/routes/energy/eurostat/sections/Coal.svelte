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

<h2 id="coal">Coal</h2>
<p>
	EU coal use is about a quarter of its 1990 level, after a short rebound in 2022 when coal stood in for scarce gas.
	Brown coal, mostly lignite, is still mined in a handful of countries.
</p>
<Sources codes={["nrg_cb_sff", "nrg_cb_sffm"]}>Quantities are in million tonnes.</Sources>

<div class="panel row">
	<BigValue title="EU hard coal use, {kpi.year}" value={kpi.hard} suffix=" Mt" />
	<BigValue title="Hard coal imports" value={kpi.hard_imports} suffix=" Mt" />
	<BigValue title="Brown coal use" value={kpi.brown} suffix=" Mt" />
</div>

<ChartBlock
	title="Supply and use"
	note="Production, imports and inland consumption of hard and brown coal, Mt."
	name="coal-supply-and-use"
	data={data.eu}
	option={seriesChart(data.eu, { yName: "Million tonnes", unit: " Mt" })}
/>

<ChartBlock
	title="Monthly deliveries"
	note="Gross inland deliveries, Mt a month."
	name="coal-monthly-deliveries"
	data={data.monthly}
	option={seriesChart(data.monthly, { xType: "time", yName: "Million tonnes per month", fmt: "num1", unit: " Mt" })}
/>

<ChartBlock
	title="Production by country"
	note="Coal production, latest year, Mt."
	name="coal-production-by-country"
	data={data.producers}
	option={barChart(data.producers, { xName: "Production, latest year (Mt)", fmt: "num1", unit: " Mt" })}
/>

<Datasets {datasets} page="solid-fossil-fuels" />
