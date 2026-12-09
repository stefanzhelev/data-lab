<!-- A tool's logo (STACK in src/lib/stack.js), in the theme's variant; decorative, the name is beside it. -->
<script>
	import { tool } from '#lib/stack.js';

	/** @type {{key: string, size?: number}} */
	let { key, size = 20 } = $props();
	const logo = $derived(tool(key));
</script>

<img src={logo.light} alt="" width={size} height={size} class="light-only" />
<img src={logo.dark} alt="" width={size} height={size} class="dark-only" />

<style>
	img {
		flex-shrink: 0;
		object-fit: contain;
	}
</style>
