<script>
	// The home page: a card per dashboard (src/lib/cards.js), filtered by topic and technology.
	// No heading: the tab title is just "Stefan Zhelev".
	import Gallery from '#lib/Gallery.svelte';
	import PageTitle from '#lib/PageTitle.svelte';
	import { cards } from '#lib/cards.js';
</script>

<PageTitle heading={false} />

<Gallery items={cards} />
