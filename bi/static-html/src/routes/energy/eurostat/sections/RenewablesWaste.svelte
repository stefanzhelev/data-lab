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

<h2 id="renewables-waste">Renewables &amp; waste</h2>
<p>
	Solar and wind capacity keep growing fast, but bioenergy, mostly wood, is still the largest renewable source by
	energy.
</p>
<Sources codes={["nrg_inf_epcrw", "nrg_cb_rw", "nrg_inf_stcs"]} />

<div class="panel row">
	<BigValue title="EU solar PV, {kpi.year}" value={kpi.solar} suffix=" GW" />
	<BigValue title="Wind" value={kpi.wind} suffix=" GW" />
	<BigValue title="Hydro" value={kpi.hydro} suffix=" GW" />
</div>

<ChartBlock
	title="Capacity by technology"
	note="Renewable electrical capacity, GW."
	name="renewable-capacity"
	data={data.capacity}
	option={seriesChart(data.capacity, { yName: "GW", unit: " GW" })}
/>

<ChartBlock
	title="Solar and wind by country"
	note="Installed capacity, latest year, GW."
	name="solar-and-wind-by-country"
	data={data.by_country}
	option={barChart(data.by_country, { xName: "Installed capacity, latest year (GW)", unit: " GW" })}
/>

<ChartBlock
	title="Bioenergy and heat"
	note="Primary production of renewables other than hydro, wind and solar power, PJ. Ambient heat from heat pumps grows fastest."
	name="bioenergy-and-heat"
	data={data.bio}
	option={seriesChart(data.bio, { kind: "area", yName: "PJ", unit: " PJ" })}
/>

<ChartBlock
	title="Solar thermal"
	note="Solar thermal collector surface, latest year, thousand m²."
	name="solar-thermal"
	data={data.solar_thermal}
	option={barChart(data.solar_thermal, { xName: "Thousand m²", unit: " thousand m²" })}
/>

<Datasets {datasets} page="renewables-and-wastes" />
