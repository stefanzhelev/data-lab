// The gallery's cards, one per page: shared by the index page (pages/index.md) and the header
// breadcrumbs (HeaderCrumbs.svelte), which link a page's topic to the gallery filtered by it.
// `href` is the page path inside the Evidence site, `topic` the text label and `stack` the tools
// shown as icons (keys of STACK in GalleryCard.svelte).
//
// Every page is a folder: pages/<href>/index.md plus the card images thumbnail.png (light theme) and
// thumbnail-dark.png next to it. A page without them gets the defaults in static/ (same file names,
// so they can be copied into a new page's folder as a starting point).
// Refresh a page's images with `uv run bi/thumbnails.py evidence <href>` and commit them.
// The page's source on GitHub (PageMeta.svelte) is pages/<href>/index.md, unless the card sets
// `source` (a path in the repo).
import { writable } from 'svelte/store';
import { addBasePath } from '@evidence-dev/sdk/utils/svelte';

export const cards = [
	{
		title: 'Customer orders',
		href: '/practice/customer-orders',
		topic: 'Practice',
		stack: ['evidence', 'duckdb'],
		description: 'Cleaning, quarantining and reconciling a deliberately messy orders feed.'
	},
	{
		title: 'Electricity transition',
		href: '/energy/electricity-transition',
		topic: 'Energy',
		stack: ['evidence', 'duckdb'],
		description: 'Who is moving off fossil electricity? OWID energy data in six charts.'
	},
	{
		title: 'Example',
		href: '/example',
		stack: ['evidence', 'duckdb'],
		description: 'Sliders that re-run a query in your browser.'
	}
];

// The thumbnails next to the pages, bundled by Vite (pages/ is the app's src/pages/), e.g.
// '/src/pages/energy/electricity-transition/thumbnail.png' -> its URL in the build.
const images = import.meta.glob('/src/pages/**/thumbnail{,-dark}.png', {
	eager: true,
	query: '?url',
	import: 'default'
});

/** A page's card images, {light, dark}, by its href; the defaults when the page has none. */
export function thumbnail(href) {
	const dir = `/src/pages${href.replace(/[#?].*$/, '').replace(/\/$/, '')}`;
	const light = images[`${dir}/thumbnail.png`];
	const dark = images[`${dir}/thumbnail-dark.png`];
	return {
		light: light ?? addBasePath('/thumbnail.png'),
		dark: dark ?? light ?? addBasePath('/thumbnail-dark.png')
	};
}

const REPO = 'https://github.com/stefanzhelev/data-lab';

/** The GitHub URL of a card's page source. */
export const sourceUrl = (card) => `${REPO}/blob/main/${card.source ?? `bi/evidence/pages${card.href}/index.md`}`;

/**
 * The gallery's current filters, {topic, technology} (null = all), while the gallery is on screen;
 * null on other pages. Written by Gallery.svelte, read by the header breadcrumbs.
 */
export const galleryFilters = writable(null);

/** The gallery URL filtered by a topic and/or technology, e.g. galleryQuery({topic: 'Energy'}) = "?topic=Energy". */
export function galleryQuery({ topic = null, technology = null } = {}) {
	const q = new URLSearchParams();
	if (topic) q.set('topic', topic);
	if (technology) q.set('technology', technology);
	const s = q.toString();
	return s ? `?${s}` : '';
}
