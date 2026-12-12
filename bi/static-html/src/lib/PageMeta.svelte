<!--
	The line under a dashboard's title (like bi/evidence/components/PageMeta.svelte): a GitHub link to
	the page's code, then the technologies it is built with (icon and name), each linking to the
	gallery filtered by it, then its publish date. Everything comes from the page's card in cards.js; PageTitle.svelte shows
	it under the <h1>, so a dashboard only needs <PageTitle />.
	Under it, on a page whose card names its Dagster groups, two lines from the Data Observability export
	(src/routes/+layout.server.js): its data status (latest materialization, assets, checks passed) and its dbt catalog
	(sources, models, tests, macros), summed over the groups, each linking to its section at the bottom.
-->
<script>
	import { galleryHref, sourceUrl } from './cards.js';
	import { asset } from '$app/paths';
	import { STACK, ordered } from './stack.js';
	import { when } from '../routes/data-stack/data-observability-and-catalog/format.js';

	/** @type {{card: import('./cards.js').Card, pipeline?: import('../routes/data-stack/data-observability-and-catalog/pipeline.js').Pipeline | null}} */
	let { card, pipeline = null } = $props();
	const sum = $derived(pipeline?.summary);
	// the Data Observability page has these sections itself
	const own = $derived(card.groups === 'all');
	const healthy = $derived(sum && sum.checks_passed === sum.checks_total && (!sum.run_status || sum.run_status === 'success'));
	/** "1 model", "3 models" @param {number} n @param {string} word */
	const count = (n, word) => `${n.toLocaleString('en-GB')} ${n === 1 ? word : `${word}s`}`;
	// Formatted in UTC so the prerendered HTML and the hydrated page agree, e.g. "3 Dec 2026".
	const date = (/** @type {string} */ iso) =>
		new Date(`${iso}T00:00:00Z`).toLocaleDateString('en-GB', {
			day: 'numeric',
			month: 'short',
			year: 'numeric',
			timeZone: 'UTC'
		});
	const tools = $derived(ordered(card.stack).filter((key) => STACK[key]).map((key) => ({ key, ...STACK[key] })));
</script>

<div class="page-meta">
	<div class="line">
	<a href={sourceUrl(card)} target="_blank" rel="noopener">
		<!-- GitHub mark (Octicons), in the text colour so it suits both themes -->
		<svg viewBox="0 0 16 16" width="16" height="16" fill="currentColor" aria-hidden="true">
			<path
				d="M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27.68 0 1.36.09 2 .27 1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.013 8.013 0 0016 8c0-4.42-3.58-8-8-8z"
			/>
		</svg>
		Code
	</a>
	{#if tools.length}
		<span class="divider" aria-hidden="true"></span>
		<ul aria-label="Built with">
			{#each tools as tool (tool.key)}
				<li>
					<a href={galleryHref({ technology: tool.key })} title="More built with {tool.name}">
						<img src={tool.light} alt="" width="16" height="16" class="light-only" />
						<img src={tool.dark} alt="" width="16" height="16" class="dark-only" />
						{tool.name}
					</a>
				</li>
			{/each}
		</ul>
	{/if}
	{#if card.published}
		<span class="divider" aria-hidden="true"></span>
		<span class="published">Published <time datetime={card.published}>{date(card.published)}</time></span>
	{/if}
	</div>
	{#if sum}
		<a class="line pipeline" href={own ? '#lineage' : '#data-status'} title="The data's status in Dagster{sum.groups.length > 1 ? `, over ${sum.groups.length} sources` : ''}">
			<img src={asset('logos/dagster.png')} alt="" width="16" height="16" />
			<span class="label">Data status</span>
			<span class="divider" aria-hidden="true"></span>
			{#if sum.materialized_at}
				<span>Materialized <time datetime={sum.materialized_at}>{when(sum.materialized_at)} UTC</time></span><span class="dot-sep">·</span>
			{/if}
			<span>{count(sum.assets, 'asset')}</span>
			<span class="dot-sep">·</span>
			<span class="checks" class:ok={healthy} class:bad={!healthy}>
				<span class="dot" aria-hidden="true"></span>{sum.checks_passed}/{sum.checks_total} checks passed
			</span>
		</a>
		<a class="line pipeline" href={own ? '#dbt-catalog' : '#data-catalog'} title="Its definitions in the dbt project">
			<img src={asset('logos/dbt.png')} alt="" width="16" height="16" />
			<span class="label">Data catalog</span>
			<span class="divider" aria-hidden="true"></span>
			<span>{count(sum.source, 'source')}</span><span class="dot-sep">·</span>
			<span>{count(sum.model, 'model')}</span><span class="dot-sep">·</span>
			<span>{count(sum.test, 'test')}</span><span class="dot-sep">·</span>
			<span>{count(sum.macro, 'macro')}</span>
		</a>
	{/if}
</div>

<style>
	.page-meta {
		display: grid;
		gap: 0.5rem;
		margin: -0.25rem 0 1.25rem;
		font-size: 0.875rem;
		line-height: 1.25rem;
	}
	.line {
		display: flex;
		flex-wrap: wrap;
		align-items: center;
		gap: 0.5rem 1rem;
	}
	.line.pipeline {
		gap: 0.25rem 0.5rem;
		width: fit-content;
	}
	.pipeline .label {
		margin-right: 0.5rem;
	}
	.pipeline .divider {
		margin-right: 0.5rem;
	}
	.dot-sep {
		opacity: 0.6;
	}
	.checks {
		display: inline-flex;
		align-items: center;
		gap: 0.35rem;
	}
	.dot {
		width: 0.5rem;
		height: 0.5rem;
		border-radius: 50%;
		background: var(--muted);
	}
	.checks.ok .dot {
		background: #2aa198;
	}
	.checks.bad .dot {
		background: #dc4c4c;
	}
	a {
		display: inline-flex;
		align-items: center;
		gap: 0.4rem;
		color: var(--muted);
		text-decoration: none;
	}
	a:hover {
		color: var(--text);
	}
	.published {
		color: var(--muted);
	}
	img {
		width: 16px;
		height: 16px;
		object-fit: contain;
	}
	.divider {
		height: 1rem;
		border-left: 1px solid var(--border);
	}
	ul {
		display: flex;
		flex-wrap: wrap;
		gap: 0.5rem 1rem;
		margin: 0;
		padding: 0;
		list-style: none;
	}
</style>
