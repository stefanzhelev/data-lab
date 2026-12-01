<!--
	The "Save image" and "Download data" buttons in the top right corner of a chart or table.
	Hidden until the pointer is over the parent (which needs the `exportable` class, app.css) or a
	button has the keyboard focus; always shown on touch screens.
	<ExportButtons onimage={() => ...} ondata={() => ...} />  (ondata is optional)
-->
<script>
	/** @type {{onimage: () => void, ondata?: () => void}} */
	let { onimage, ondata } = $props();
</script>

<div class="export-buttons">
	<button type="button" onclick={onimage} title="Save image (PNG)" aria-label="Save image">
		<svg viewBox="0 0 24 24" aria-hidden="true"
			><rect x="3" y="4" width="18" height="16" rx="2" /><circle cx="9" cy="10" r="2" /><path d="m21 16-5-5-9 9" /></svg
		>
	</button>
	{#if ondata}
		<button type="button" onclick={ondata} title="Download data (CSV)" aria-label="Download data">
			<svg viewBox="0 0 24 24" aria-hidden="true"
				><path d="M12 3v12m-5-5 5 5 5-5" /><path d="M4 17v2a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-2" /></svg
			>
		</button>
	{/if}
</div>

<style>
	.export-buttons {
		position: absolute;
		top: 0;
		right: 0;
		z-index: 5;
		display: flex;
		gap: 0.25rem;
		opacity: 0;
		transition: opacity 0.15s;
	}
	:global(.exportable:hover) > .export-buttons,
	.export-buttons:focus-within {
		opacity: 1;
	}
	/* touch screens have no hover: keep the buttons visible */
	@media (hover: none) {
		.export-buttons {
			opacity: 1;
		}
	}
	button {
		display: grid;
		place-items: center;
		width: 2rem;
		height: 2rem;
		padding: 0;
		color: var(--muted);
		background: var(--surface);
		border: 1px solid var(--border);
		border-radius: 6px;
		cursor: pointer;
	}
	button:hover {
		color: var(--text);
		border-color: var(--muted);
	}
	svg {
		width: 1rem;
		height: 1rem;
		fill: none;
		stroke: currentColor;
		stroke-width: 2;
		stroke-linecap: round;
		stroke-linejoin: round;
	}
</style>
