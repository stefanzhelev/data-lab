<!--
	Breadcrumbs (Home › Energy › Electricity transition) shown in the header bar, right after the logo.
	Evidence's header has no slot, so this is a fixed layer laid over it with the header's own
	height and container classes (h-12, max-w-7xl, px-5 sm:px-6 md:px-12), shifted right by the logo's
	width; only the links take clicks. Evidence's own breadcrumbs are turned off in +layout.svelte.
	On the gallery (home) page, a picked topic shows as Home › topic, Home linking back to all
	topics (keeping the technology filter). A page with a gallery card (cards.js) that has a topic gets Home › topic › title, the topic
	linking to the gallery filtered by it (?topic=…). Other pages follow the URL like Evidence's:
	folders that are not pages are shown as plain text, and pages use their frontmatter title.
-->
<script>
	import { page } from '$app/stores';
	import { addBasePath } from '@evidence-dev/sdk/utils/svelte';
	import { cards, galleryFilters, galleryQuery } from './cards.js';

	export let fileTree;

	const base = addBasePath('/').replace(/\/$/, ''); // "/evidence" (evidence.config.yaml)
	const label = (part) => decodeURIComponent(part).replace(/[-_]/g, ' ').replace(/^./, (c) => c.toUpperCase());

	$: crumbs = (() => {
		const parts = $page.url.pathname.slice(base.length).split('/').filter(Boolean);
		const filters = $galleryFilters;
		if (!parts.length && filters?.topic) {
			// the current URL without ?topic, keeping the technology and anything else (e.g. ?demo)
			const url = new URL(location.href);
			url.searchParams.delete('topic');
			const home = url.pathname + url.search.replace(/=(?=&|$)/g, '');
			return [{ href: home, title: 'Home' }, { href: null, title: filters.topic }];
		}
		const out = [{ href: addBasePath('/'), title: 'Home' }];
		let node = fileTree;
		parts.forEach((part, i) => {
			node = node?.children?.[part];
			out.push({
				href: node?.isPage ? addBasePath('/' + parts.slice(0, i + 1).join('/')) : null,
				title: node?.frontMatter?.title ?? node?.title ?? label(part)
			});
		});
		const card = cards.find((c) => c.href === '/' + parts.join('/'));
		if (card?.topic) {
			const topic = { href: addBasePath('/') + galleryQuery({ topic: card.topic }), title: card.topic };
			return [out[0], topic, out[out.length - 1]];
		}
		return out;
	})();
</script>

<div class="pointer-events-none fixed inset-x-0 top-0 z-50 h-12 print:hidden">
	<div class="mx-auto flex h-full max-w-7xl items-center px-5 sm:px-6 md:px-12">
		<!-- the logo is 214px wide (data-lab.svg, 214×32 shown at its own size); breadcrumbs 18px (text-lg) under its 24px name -->
		<!-- mr-10 keeps clear of the ⋯ menu; on phones only the current page is shown -->
		<nav aria-label="Breadcrumb" class="ml-[214px] mr-10 flex min-w-0 items-center gap-2 overflow-hidden whitespace-nowrap pl-3 text-lg text-base-content-muted">
			{#each crumbs as crumb, i}
				{@const last = i === crumbs.length - 1}
				<span aria-hidden="true" class="text-base-content-muted/60 {i > 0 ? 'hidden sm:inline' : ''}">{i === 0 ? '/' : '›'}</span>
				{#if crumb.href && !last}
					<a href={crumb.href} class="pointer-events-auto hidden truncate hover:text-base-content hover:underline sm:inline">{crumb.title}</a>
				{:else if !last}
					<span class="hidden truncate sm:inline">{crumb.title}</span>
				{:else}
					<span class="truncate text-base-content" aria-current="page">{crumb.title}</span>
				{/if}
			{/each}
		</nav>
	</div>
</div>
