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

<h2 id="hydrogen">Hydrogen</h2>
<p>
	The EU makes nearly all of its hydrogen from fossil fuels, mostly natural gas, and uses most of it in refineries.
	Electrolysis is still a few percent of production.
</p>
<Sources codes={["nrg_cb_h2", "nrg_ind_psth2"]}>
	Eurostat collects these statistics from 2022. Quantities are in petajoules.
</Sources>

<div class="panel row">
	<BigValue title="EU hydrogen production, {kpi.year}" value={kpi.total} suffix=" PJ" />
	<BigValue title="Made from natural gas" value={kpi.gas_share} fmt="pct1" />
	<BigValue title="By electrolysis" value={kpi.electrolysis_share} fmt="pct1" />
</div>

<ChartBlock
	title="Production by route"
	note="Production by technology, PJ. The EU total is published from 2024; country figures start in 2022."
	name="hydrogen-production-by-route"
	data={data.routes}
	option={seriesChart(data.routes, { kind: "bar", yName: "PJ", fmt: "num0", unit: " PJ" })}
/>

<ChartBlock
	title="Uses"
	note="Main uses of hydrogen, latest year, PJ."
	name="hydrogen-uses"
	data={data.uses}
	option={barChart(data.uses, { xName: "PJ", fmt: "num1", unit: " PJ" })}
/>

<ChartBlock
	title="Production by country"
	note="Hydrogen production by technology, latest year, PJ."
	name="hydrogen-production-by-country"
	data={data.producers}
	option={barChart(data.producers, { xName: "Hydrogen production, latest year (PJ)", fmt: "num1", unit: " PJ" })}
/>

<Datasets {datasets} page="hydrogen" />
