// The gallery's cards on the home page, one per dashboard. `href` is the page's path: its code is
// src/routes/<href>/+page.svelte and its data comes from sources/<source>/<href>/ (see the README).
// Titles are in title case (they are the pages' <h1> and tab titles, PageTitle.svelte).
// `published` is the page's publish date (YYYY-MM-DD), shown in its header (PageMeta.svelte).
// `topic` is the text label, `stack` the tools shown as icons (keys of STACK in stack.js); both are
// the gallery's filters. `groups` are the Dagster asset groups the page's charts come from: the lines
// under its title sum their status and dbt catalog, and its Data Status and Data Catalog sections show
// them (src/routes/+layout.server.js); 'all' is every group, on the Data Observability page itself.
// A card's images are thumbnail.png (light theme) and thumbnail-dark.png in the page's folder;
// pages without them get the defaults in static/.
import { asset, resolve } from '$app/paths';

/** The site's name: the header logo, and the end of every browser tab title (PageTitle.svelte). */
export const SITE = 'Stefan Zhelev';

/** @typedef {{title: string, href: string, published: string, topic: string, stack: string[], description: string, source?: string, groups?: string[] | 'all'}} Card */

/** @type {Card[]} */
export const cards = [
	{
		title: 'Electricity Transition',
		href: '/energy/electricity-transition/',
		groups: ['owid_energy'],
		published: '2026-12-01',
		topic: 'Energy',
		stack: ['dagster', 'dbt', 'duckdb', 'html', 'claude-code'],
		description: 'Who is moving off fossil electricity? OWID energy data in six charts, with Dagster, dbt and DuckDB.'
	},
	{
		title: 'EU Energy Report',
		href: '/energy/eurostat/',
		groups: ['eurostat_energy'],
		published: '2026-12-01',
		topic: 'Energy',
		stack: ['dagster', 'dbt', 'duckdb', 'html', 'claude-code'],
		description:
			'The EU energy system in fourteen sections, from supply and imports to prices, on Eurostat data with Dagster, dbt and DuckDB.'
	},
	{
		title: 'Anthropic Economic Index',
		href: '/ai/anthropic-economic-index/',
		groups: ['anthropic_economic_index'],
		published: '2026-12-02',
		topic: 'AI',
		stack: ['dagster', 'dbt', 'duckdb', 'html', 'claude-code'],
		description:
			'How people use Claude: use cases, automation, countries and tasks across five periods of Anthropic’s Economic Index, with Dagster, dbt and DuckDB.'
	},
	{
		title: 'AI Data Centers',
		href: '/ai/ai-data-centers/',
		groups: ['epoch_ai_data_centers'],
		published: '2026-12-02',
		topic: 'AI',
		stack: ['dagster', 'dbt', 'duckdb', 'html', 'claude-code'],
		description:
			'How fast AI compute is being built: power, chips and cost of the largest AI data centers, built and planned, on Epoch AI data with Dagster, dbt and DuckDB.'
	},
	{
		title: 'The European AI Adoption Gap',
		href: '/ai/european-ai-adoption-gap/',
		groups: ['eurostat_ai_adoption'],
		published: '2026-12-03',
		topic: 'AI',
		stack: ['dagster', 'dbt', 'duckdb', 'html', 'claude-code'],
		description:
			'How far AI has spread in Europe: enterprises by country, size and sector, and people using generative AI, on Eurostat data with Dagster, dbt and DuckDB.'
	},
	{
		title: 'Financial Access',
		href: '/fintech/financial-access/',
		groups: ['imf_financial_access'],
		published: '2026-12-03',
		topic: 'Fintech',
		stack: ['dagster', 'dbt', 'duckdb', 'html', 'claude-code'],
		description:
			'Who can reach a bank: branches, ATMs, accounts, mobile money and the gender gap in about 190 countries, on the IMF’s Financial Access Survey with Dagster, dbt and DuckDB.'
	},
	{
		title: 'Global Findex',
		href: '/fintech/global-findex/',
		groups: ['world_bank_findex'],
		published: '2026-12-03',
		topic: 'Fintech',
		stack: ['dagster', 'dbt', 'duckdb', 'html', 'claude-code'],
		description:
			'Who has an account, and how adults pay, save, borrow and cope with emergencies in about 140 economies, on the World Bank’s Global Findex 2025 with Dagster, dbt and DuckDB.'
	},
	{
		title: 'Cashless Payments',
		href: '/fintech/cashless-payments/',
		groups: ['bis_cpmi_payments'],
		published: '2026-12-03',
		topic: 'Fintech',
		stack: ['dagster', 'dbt', 'duckdb', 'html', 'claude-code'],
		description:
			'How people pay in 26 economies: cards, credit transfers, fast payments, cheques and cash, on the BIS’s CPMI payment statistics with Dagster, dbt and DuckDB.'
	},
	{
		title: 'The Self-Hosted Data Stack',
		href: '/data-stack/self-hosted-data-stack/',
		published: '2026-12-03',
		topic: 'Data Engineering',
		stack: ['dagster', 'dbt', 'ducklake', 'html', 'kubernetes', 'fluxcd', 'harbor', 'forgejo', 'authentik', 'headscale', 'vault', 'claude-code'],
		description:
			'Twelve open tools for a data platform you run yourself, from Kubernetes and Flux to Dagster, dbt, DuckLake and static pages, and where the complexity hides.',
		source: 'infra'
	},
	{
		title: 'Data Observability And Catalog',
		href: '/data-stack/data-observability-and-catalog/',
		groups: 'all',
		published: '2026-12-06',
		topic: 'Data Engineering',
		stack: ['dagster', 'dbt', 'duckdb', 'html', 'claude-code'],
		description:
			'Dagster’s lineage view and a searchable dbt catalog as a static page: every asset from raw files to page data, its last materialization, its dbt checks and the latest runs, and every model, source, test and macro, exported to JSON.'
	},
	{
		title: 'Data Platforms Compared',
		href: '/data-stack/data-platforms/',
		groups: ['data_platforms'],
		published: '2026-12-08',
		topic: 'Data Engineering',
		stack: ['dagster', 'dbt', 'ducklake', 'duckdb', 'clickhouse', 'snowflake', 'iceberg', 'claude-code'],
		description:
			'One raw-to-curated pipeline on in-memory DuckDB, ClickHouse, DuckLake, DuckLake published as Iceberg and Snowflake: where the time goes, and what each extra layer buys for it.',
		source: 'data-platforms'
	},
	{
		title: 'Static BI as Code',
		href: '/data-stack/static-bi/',
		published: '2026-12-02',
		topic: 'Data Engineering',
		stack: ['html', 'evidence', 'observable', 'marimo', 'claude-code'],
		description:
			'Evidence, Observable, marimo and static HTML build the same dashboard: build, agents, Git, deployment, interactivity and load time compared.'
	}
];

const images = import.meta.glob('/src/routes/**/thumbnail{,-dark}.png', {
	eager: true,
	query: '?url',
	import: 'default'
});

/** A page's card images, {light, dark}, by its href; the defaults in static/ when it has none. @param {string} href */
export function thumbnail(href) {
	const dir = `/src/routes${href.replace(/\/$/, '')}`;
	const light = /** @type {string | undefined} */ (images[`${dir}/thumbnail.png`]);
	const dark = /** @type {string | undefined} */ (images[`${dir}/thumbnail-dark.png`]);
	return {
		light: light ?? asset('thumbnail.png'),
		dark: dark ?? light ?? asset('thumbnail-dark.png')
	};
}

/** A page's href with the site's base path. @param {string} href */
export const link = (href) => resolve(/** @type {any} */ (href));

/**
 * The card for a page, by its route id (page.route.id, e.g. "/energy/eurostat"), for the page header
 * and title. Not by URL: while prerendering, resolve() gives relative paths ("../energy/eurostat/"), so
 * the prerendered HTML had no card and showed the site name until the page hydrated.
 * @param {string | null} routeId
 */
export const cardFor = (routeId) => cards.find((c) => c.href.replace(/\/$/, '') === routeId);

/** The gallery filtered by a topic and/or technology, e.g. galleryHref({topic: 'Energy'}) = "/?topic=Energy". */
export function galleryHref({ topic = '', technology = '' } = {}) {
	const q = new URLSearchParams();
	if (topic) q.set('topic', topic);
	if (technology) q.set('technology', technology);
	const s = q.toString();
	return resolve('/') + (s ? `?${s}` : '');
}

/** The repository on GitHub: the header's GitHub link, and the base of the pages' code links. */
export const REPO = 'https://github.com/stefanzhelev/data-lab';

/**
 * The GitHub URL of a page's code: its folder, src/routes/<href> (the page, its load function and
 * any section components), unless the card sets `source` (a path in the repo).
 * @param {Card} card
 */
export const sourceUrl = (card) =>
	`${REPO}/tree/main/${card.source ?? `bi/static-html/src/routes${card.href.replace(/\/$/, '')}`}`;
