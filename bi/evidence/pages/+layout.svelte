<script>
	// Evidence's default layout with the site logo (the stefanzhelev avatar and the site name,
	// static/data-lab.svg) instead of Evidence's wordmark, and no sidebar: the index page's gallery
	// is the navigation. One `logo` (not lightLogo/darkLogo): the mobile menu drawer only reads
	// `logo` and would otherwise fall back to the Evidence wordmark. Logo URLs are used as given, so
	// it carries the site's basePath (/evidence, evidence.config.yaml). The favicons in static/ (favicon.ico,
	// icon.svg, apple-touch-icon.png, icon-192/512.png) are stefanzhelev.com's and replace Evidence's.
	import '@evidence-dev/tailwind/fonts.css';
	import '../app.css';
	import { onMount } from 'svelte';
	import { EvidenceDefaultLayout } from '@evidence-dev/core-components';
	import { showQueries } from '@evidence-dev/component-utilities/stores';
	import HeaderCrumbs from '$lib/HeaderCrumbs.svelte';
	import { addBasePath } from '@evidence-dev/sdk/utils/svelte';
	export let data;

	// Queries start hidden on every visit. Evidence remembers the "Show queries" toggle (⋯ menu) in
	// localStorage, and `npm run dev` turns it on by default; the toggle still works within a visit.
	onMount(() => {
		try {
			if (!sessionStorage.getItem('data-lab-queries')) {
				showQueries.set(false);
				sessionStorage.setItem('data-lab-queries', 'reset');
			}
		} catch (e) {}
	});
</script>

<!-- builtWithEvidence={false}: no "Built with Evidence" link. hideBreadcrumbs: they are shown in
	the header instead (HeaderCrumbs). -->
<EvidenceDefaultLayout {data} logo={addBasePath('/data-lab.svg')} homePageName="Stefan Zhelev" hideSidebar
	hideBreadcrumbs builtWithEvidence={false}>
	<slot slot="content" />
</EvidenceDefaultLayout>
<HeaderCrumbs fileTree={data?.pagesManifest} />

<style>
	/* Evidence shows the logo 20px high (h-5); ours is drawn for 32px (static/data-lab.svg). */
	:global(header img[src$='/data-lab.svg']) {
		height: 2rem;
	}
</style>
