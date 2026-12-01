<script>
	import BigValue from "#lib/BigValue.svelte";
	import { barChart, seriesChart } from "#lib/charts.js";
	import { objects } from "#lib/data.js";
	import ChartBlock from "./ChartBlock.svelte";
	import Datasets from "./Datasets.svelte";
	import Sources from "./Sources.svelte";
	/** @type {{data: Record<string, any>, datasets: import("#lib/data.js").Table}} */
	let { data, datasets } = $props();
</script>

<h2 id="oil">Oil</h2>
<p>
	Oil is the EU's largest energy source, and diesel is most of it. Nearly all crude is imported, and member states hold
	emergency stocks against supply shocks.
</p>
<Sources codes={["nrg_cb_oilm", "nrg_cb_cosm", "nrg_stk_oem"]} />

<ChartBlock
	title="Deliveries by product"
	note="Gross inland deliveries, thousand tonnes a month. Jet fuel collapsed in 2020 and has since recovered."
	name="oil-deliveries-by-product"
	data={data.products}
	option={seriesChart(data.products, { xType: "time", yName: "Thousand tonnes", unit: " kt" })}
/>

<ChartBlock
	title="Crude import price"
	note="Volume-weighted average price of crude imports, USD per barrel. About twenty member states reported a price until 2019 and about nine since 2020, so recent values rest on fewer countries."
	name="crude-import-price"
	data={data.crude}
	option={seriesChart(data.crude, { xType: "time", series: ["usd_per_bbl"], names: { usd_per_bbl: "Crude import price" }, yName: "USD per barrel", fmt: "num0", unit: " USD/bbl" })}
/>

<ChartBlock
	title="Crude imports"
	note="Crude oil imports of all reporting member states, million barrels a month."
	name="crude-imports"
	data={data.crude}
	option={seriesChart(data.crude, { kind: "bar", xType: "time", series: ["million_bbl"], names: { million_bbl: "Crude imports" }, yName: "Million barrels", fmt: "num0", unit: " million bbl" })}
/>

<ChartBlock
	title="Emergency stocks"
	note="Emergency stocks in days, at each country's latest reported month. The EU requires at least 90 days of net imports or 61 days of consumption, whichever is greater."
	name="oil-emergency-stocks"
	data={data.stocks}
	option={barChart(data.stocks, { xName: "Emergency stocks, days equivalent", unit: " days", marks: [{ value: 90, label: "90 days" }] })}
/>

<Datasets {datasets} page="oil" />
