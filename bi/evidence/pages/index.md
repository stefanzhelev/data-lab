---
title: Stefan Zhelev · Evidence
hide_title: true  # still the browser tab title; the page opens with the filters
hide_toc: true    # no "On this page" column, so the gallery gets the full width
---

<script>
	import Gallery from '$lib/Gallery.svelte';
	import { cards } from '$lib/cards.js';
	import { demoCards } from '$lib/demoCards.js';

	// The cards are in components/cards.js. ?demo adds placeholder cards (components/demoCards.js)
	// for trying the filters with a full catalog. Read in the browser: the prerendered page has
	// no query string. (Evidence pages import onMount already.)
	let items = cards;
	onMount(() => {
		if (new URLSearchParams(location.search).has('demo')) items = [...cards, ...demoCards];
	});
</script>

<Gallery {items}/>
