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

<h2 id="gas">Gas</h2>
<p>
	EU gas use fell sharply after Russia cut supplies in 2022 and has stayed lower since. Norway is now the largest
	supplier, and imports from the United States have more than doubled.
</p>
<Sources codes={["nrg_cb_gasm", "nrg_ti_gas"]}>Quantities are in petajoules, gross calorific value.</Sources>

<div class="panel row">
	<BigValue
		title="EU gas use, 12 months to {kpi.latest}"
		value={kpi.last_12m}
		suffix=" PJ"
		comparison={kpi.vs_2019_21}
		comparisonFmt="pct1"
		comparisonTitle="vs 2019–21 average"
		downIsGood
	/>
</div>

<ChartBlock
	title="Consumption and production"
	note="Monthly, PJ. Gaps in production are months with confidential country figures. Imports are left out because the EU series includes trade between member states."
	name="gas-consumption-and-production"
	data={data.eu}
	option={seriesChart(data.eu, { xType: "time", yName: "PJ per month", unit: " PJ" })}
/>

<ChartBlock
	title="Seasonal cycle"
	note="Consumption by calendar month for the last six years, PJ."
	name="gas-seasonal-cycle"
	data={data.season}
	option={seriesChart(data.season, { yName: "PJ", unit: " PJ" })}
/>

<ChartBlock
	title="Imports by origin"
	note="Imports from outside the EU, PJ: the six largest origins since 2015, with the rest grouped."
	name="gas-imports-by-origin"
	data={data.origin}
	option={seriesChart(data.origin, { kind: "bar", yName: "PJ", unit: " PJ" })}
/>

<Datasets {datasets} page="natural-gas" />
