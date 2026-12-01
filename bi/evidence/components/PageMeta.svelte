<!--
	The line under a dashboard page's title: a GitHub link to the page's source, then the
	technologies it is built with (icon and name), each linking to the gallery filtered by it.
	Everything comes from the page's card in cards.js (found by the page's path), so a page only needs
	<PageMeta/> at its top; pages without a card show nothing.
-->
<script>
	import { page } from '$app/stores';
	import { addBasePath } from '@evidence-dev/sdk/utils/svelte';
	import { STACK } from './GalleryCard.svelte';
	import { cards, galleryQuery, sourceUrl } from './cards.js';

	const base = addBasePath('/').replace(/\/$/, ''); // "/evidence" (evidence.config.yaml)
	$: path = $page.url.pathname.slice(base.length).replace(/\/$/, '') || '/';
	$: card = cards.find((c) => c.href === path);
	$: tools = (card?.stack ?? []).filter((key) => STACK[key]).map((key) => ({ key, ...STACK[key] }));
</script>

{#if card}
	<div class="not-prose -mt-2 mb-6 flex flex-wrap items-center gap-x-4 gap-y-2 text-sm leading-5 text-base-content-muted">
		<a href={sourceUrl(card)} target="_blank" rel="noopener"
			class="inline-flex items-center gap-1.5 text-base-content-muted no-underline hover:text-base-content">
			<!-- GitHub mark (Octicons), in the text colour so it suits both themes -->
			<svg viewBox="0 0 16 16" width="16" height="16" fill="currentColor" aria-hidden="true">
				<path d="M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27.68 0 1.36.09 2 .27 1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.013 8.013 0 0016 8c0-4.42-3.58-8-8-8z"/>
			</svg>
			Code
		</a>
		{#if tools.length}
			<span aria-hidden="true" class="h-4 border-l border-base-300"></span>
			<ul class="m-0 flex list-none flex-wrap items-center gap-x-4 gap-y-2 p-0" aria-label="Built with">
				{#each tools as tool (tool.key)}
					<li class="m-0 flex p-0">
						<a href={addBasePath('/') + galleryQuery({ technology: tool.key })}
							title="More built with {tool.name}"
							class="inline-flex items-center gap-1.5 text-base-content-muted no-underline hover:text-base-content">
							<img src={tool.light} alt="" width="16" height="16" class="block h-4 w-4 dark:hidden" />
							<img src={tool.dark} alt="" width="16" height="16" class="hidden h-4 w-4 dark:block" />
							{tool.name}
						</a>
					</li>
				{/each}
			</ul>
		{/if}
	</div>
{/if}
