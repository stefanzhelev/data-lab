<!-- Power prices and gas prices: the same charts on different datasets. -->
<script>
	import BigValue from "#lib/BigValue.svelte";
	import { barChart, seriesChart } from "#lib/charts.js";
	import { objects } from "#lib/data.js";
	import ChartBlock from "./ChartBlock.svelte";
	import Datasets from "./Datasets.svelte";
	import Sources from "./Sources.svelte";
	import ButtonGroup from "#lib/ButtonGroup.svelte";
	import { useSplit } from "#lib/split.svelte.js";
	import { DIR } from "./eurostat.js";

	/**
	 * @type {{
	 *   data: Record<string, any>, datasets: import("#lib/data.js").Table,
	 *   section: "power-prices" | "gas-prices", id: string, title: string, intro: string,
	 *   codes: string[], note: string, page: string, componentsNote: string
	 * }}
	 */
	let { data, datasets, section, id, title, intro, codes, note, page, componentsNote } = $props();
	const kpi = $derived(objects(data.kpi)[0]);
	const CURRENCIES = [{ value: "EUR", label: "Euro" }, { value: "PPS", label: "PPS" }];
	let currency = $state("EUR");
	const latest = useSplit(() => [`${DIR}/${section}/latest`, data.latest], () => ({ currency }));
</script>

<h2 {id}>{title}</h2>
<p>{intro}</p>
<Sources {codes}>{note}</Sources>

<div class="panel row">
	<BigValue
		title="EU household price, {kpi.semester}"
		value={kpi.household}
		fmt="eur3"
		suffix=" /kWh"
		comparison={kpi.yoy}
		comparisonFmt="pct1"
		comparisonTitle="in a year"
		downIsGood
	/>
	<BigValue title="Non-household, excl. VAT" value={kpi.business} fmt="eur3" suffix=" /kWh" />
</div>

<ChartBlock
	title="Prices over time"
	note="Average price, EUR per kWh: households with all taxes, businesses excluding VAT."
	name="{section}-over-time"
	data={data.eu}
	option={seriesChart(data.eu, { yName: "EUR per kWh", fmt: "eur2", unit: " /kWh" })}
/>

<ChartBlock
	title="Household prices by country"
	note="Latest half-year, all taxes included. PPS adjusts for price levels in each country."
	name="{section}-households-{currency}"
	data={latest.table}
	option={barChart(latest.table, { xName: `${currency} per kWh, ${kpi.semester}`, fmt: "num3", unit: ` ${currency}/kWh` })}
>
	{#snippet controls()}
		<ButtonGroup label="Currency" options={CURRENCIES} bind:value={currency} />
	{/snippet}
</ChartBlock>

<ChartBlock
	title="Price components"
	note={componentsNote}
	name="{section}-components"
	data={data.components}
	option={barChart(data.components, { xName: "EUR per kWh", fmt: "num3", unit: " EUR/kWh" })}
/>

<Datasets {datasets} {page} />
