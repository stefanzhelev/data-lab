<script>
	import BigValue from "#lib/BigValue.svelte";
	import { barChart, seriesChart } from "#lib/charts.js";
	import { objects } from "#lib/data.js";
	import ChartBlock from "./ChartBlock.svelte";
	import Datasets from "./Datasets.svelte";
	import Sources from "./Sources.svelte";
	import Dropdown from "#lib/Dropdown.svelte";
	import { options, pivot } from "#lib/data.js";
	import { useSplit } from "#lib/split.svelte.js";
	import { DIR } from "./eurostat.js";
	/** @type {{data: Record<string, any>, datasets: import("#lib/data.js").Table}} */
	let { data, datasets } = $props();
	const kpi = $derived(objects(data.kpi)[0]);

	let country = $state("Germany");
	const origin = useSplit(() => [`${DIR}/imports/oil_origin`, data.oil_origin], () => ({ country }));
	// long (year, origin, share): each country has its own origins
	const originWide = $derived(pivot(origin.table, "year", "origin", "share"));
</script>

<h2 id="imports">Imports</h2>
<p>The EU imports well over half of its energy, including almost all of its oil and about 85% of its gas.</p>
<Sources codes={["nrg_ind_id", "nrg_ind_idooil"]} />

<div class="panel row">
	<BigValue title="EU import dependency, {kpi.year}" value={kpi.total} fmt="pct1" />
	<BigValue title="Oil" value={kpi.oil} fmt="pct1" />
	<BigValue title="Natural gas" value={kpi.gas} fmt="pct1" />
	<BigValue title="Solid fossil fuels" value={kpi.coal} fmt="pct1" />
</div>

<ChartBlock
	title="By fuel"
	note="Net imports as a share of gross available energy, %. Values above 100% mean imports also went into stocks."
	name="import-dependency-by-fuel"
	data={data.eu}
	option={seriesChart(data.eu, { yName: "Net imports, share of gross available energy (%)", fmt: "num0", unit: "%" })}
/>

<ChartBlock
	title="By country"
	note="Import dependency for all fuels, latest year, %. Negative values are net exporters."
	name="import-dependency-by-country"
	data={data.latest}
	option={barChart(data.latest, { unit: "%", xName: "Import dependency, all fuels (%)" })}
/>

<ChartBlock
	title="Oil origins by country"
	note="Share of each origin in the country's oil imports, % (its seven largest origins; the rest as Other). Russian oil disappears from most countries after the 2022 embargo."
	name="oil-origins-{country}"
	data={origin.table}
	option={seriesChart(originWide, { kind: "bar", yName: "Share of oil imports (%)", fmt: "num0", unit: "%" })}
>
	{#snippet controls()}
		<Dropdown label="Country" options={options(data.oil_origin.index, "country")} bind:value={country} />
	{/snippet}
</ChartBlock>

<Datasets {datasets} page="import-dependency" />
