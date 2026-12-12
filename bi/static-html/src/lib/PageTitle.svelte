<!--
	A page's title, the same on every dashboard: the <h1> and the browser tab's "<title> · Stefan Zhelev",
	and under the <h1> of a dashboard, the link to its code and its technologies (PageMeta.svelte).
	It all comes from the page's card in cards.js, so it is written in one place:

	<PageTitle />                  on a dashboard (its card's title)
	<PageTitle title="About" />    elsewhere
	<PageTitle heading={false} />  only the tab title, no <h1> (the home page: "Stefan Zhelev")
-->
<script>
	import { page } from '$app/state';
	import PageMeta from './PageMeta.svelte';
	import { SITE, cardFor } from './cards.js';

	/** @type {{title?: string, heading?: boolean}} */
	let { title, heading = true } = $props();

	const card = $derived(cardFor(page.route.id));
	const text = $derived(title ?? card?.title ?? SITE);
</script>

<svelte:head>
	<title>{text === SITE ? SITE : `${text} · ${SITE}`}</title>
</svelte:head>

{#if heading}
	<h1>{text}</h1>
	{#if card}<PageMeta {card} pipeline={page.data.pipeline} />{/if}
{/if}
