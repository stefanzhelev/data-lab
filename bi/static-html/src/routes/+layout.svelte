<script>
	// The site header (logo, the page's topic and title, GitHub link, theme toggle) around every page,
	// and on dashboards (pages with a card) the "On this page" column on the right of wide screens and,
	// for those whose card names their Dagster groups, the Data Status and Data Catalog sections at the
	// bottom (data from +layout.server.js).
	import '../app.css';
	import { page } from '$app/state';
	import { asset, resolve } from '$app/paths';
	import OnThisPage from '#lib/OnThisPage.svelte';
	import PipelineSections from './data-stack/data-observability-and-catalog/PipelineSections.svelte';
	import { REPO, SITE, cardFor, galleryHref } from '#lib/cards.js';
	import { theme, toggleTheme } from '#lib/theme.svelte.js';

	/** @type {{children: import('svelte').Snippet}} */
	let { children } = $props();

	const card = $derived(cardFor(page.route.id));
</script>

<header>
	<a href={resolve('/')} class="home">
		<!-- the stefanzhelev avatar and the site name, the same logo as the Evidence site -->
		<!-- the text in the theme's accent: one file per theme, since an <img> can't use CSS variables -->
		<img src={asset('data-lab-light.svg')} alt={SITE} height="32" class="light-only" />
		<img src={asset('data-lab.svg')} alt={SITE} height="32" class="dark-only" />
	</a>
	{#if card}
		<nav aria-label="Breadcrumbs">
			<span class="sep">/</span>
			<a href={galleryHref({ topic: card.topic })}>{card.topic}</a>
			<span class="sep">/</span>
			<span class="current">{card.title}</span>
		</nav>
	{/if}
	<a href={REPO} class="icon-button github" target="_blank" rel="noopener" title="Code on GitHub" aria-label="Code on GitHub">
		<!-- GitHub mark (Octicons), in the text colour so it suits both themes -->
		<svg viewBox="0 0 16 16" width="18" height="18" fill="currentColor" aria-hidden="true">
			<path
				d="M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27.68 0 1.36.09 2 .27 1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.013 8.013 0 0016 8c0-4.42-3.58-8-8-8z"
			/>
		</svg>
	</a>
	<button type="button" class="icon-button" onclick={toggleTheme} aria-label="Switch to {theme.mode === 'dark' ? 'light' : 'dark'} theme">
		{theme.mode === 'dark' ? '☀︎' : '☾'}
	</button>
</header>

<div class="page" class:dashboard={!!card}>
	<main>
		{@render children()}
		{#if page.data.pipeline?.detail}
			{#key page.url.pathname}<PipelineSections pipeline={page.data.pipeline} />{/key}
		{/if}
	</main>
	{#if card}
		<aside>
			{#key page.url.pathname}<OnThisPage />{/key}
		</aside>
	{/if}
</div>

<style>
	header {
		position: sticky;
		top: 0;
		z-index: 10;
		display: flex;
		align-items: center;
		gap: 0.75rem;
		padding: 0.6rem 1.25rem;
		background: color-mix(in srgb, var(--page) 90%, transparent);
		backdrop-filter: blur(6px);
		border-bottom: 1px solid var(--border);
	}
	.home img {
		height: 2rem;
		width: auto;
	}
	.home {
		display: flex;
		align-items: center;
		gap: 0.6rem;
		color: var(--text);
		text-decoration: none;
		font-weight: 600;
	}
	nav {
		display: flex;
		gap: 0.75rem;
		color: var(--muted);
		font-size: 0.95rem;
		min-width: 0;
		white-space: nowrap;
		overflow: hidden;
		text-overflow: ellipsis;
	}
	nav a {
		color: inherit;
		text-decoration: none;
	}
	nav a:hover {
		color: var(--text);
	}
	.current {
		color: var(--text);
		/* a long title is cut with an ellipsis on a narrow screen (the nav clips, but only an element
		   with its own overflow gets the ellipsis) */
		min-width: 0;
		overflow: hidden;
		text-overflow: ellipsis;
	}
	/* the page: content, and on dashboards an "On this page" column when there is room for it */
	.page {
		max-width: 72rem;
		margin: 0 auto;
		padding: 1.5rem 1.25rem 4rem;
	}
	aside {
		display: none;
	}
	@media (min-width: 75rem) {
		.page.dashboard {
			display: grid;
			grid-template-columns: minmax(0, 1fr) 13rem;
			gap: 3rem;
			max-width: 88rem;
		}
		aside {
			display: block;
		}
	}
	main {
		min-width: 0;
	}

	/* the GitHub link and the theme switch: two square buttons at the right end */
	.icon-button {
		display: grid;
		place-items: center;
		flex-shrink: 0;
		font-size: 1.1rem;
		width: 2.25rem;
		height: 2.25rem;
		color: var(--text);
		background: none;
		border: 1px solid var(--border);
		border-radius: 6px;
		cursor: pointer;
	}
	.icon-button:hover {
		border-color: var(--muted);
	}
	.github {
		margin-left: auto;
	}
</style>
