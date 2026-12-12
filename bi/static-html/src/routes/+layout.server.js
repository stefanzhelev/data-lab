// On a dashboard whose card names the Dagster groups its charts come from (`groups` in
// src/lib/cards.js), their slice of the Data Status And Catalog export: the summary for the lines under the
// title (PageMeta.svelte) and the assets, checks and catalog for the Data Status and Data Catalog
// sections at the bottom (PipelineSections.svelte). A server load, so only the slice is inlined into
// the prerendered page, not the whole export.
import { cardFor } from '#lib/cards.js';
import { pipeline } from './data-stack/data-observability-and-catalog/pipeline.js';

export async function load({ fetch, route }) {
	const groups = cardFor(route.id)?.groups;
	return { pipeline: groups ? await pipeline(fetch, groups) : null };
}
