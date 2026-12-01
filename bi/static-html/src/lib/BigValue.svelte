<!--
	A headline number, like Evidence's <BigValue>, with an optional comparison underneath:
	<BigValue title="Low-carbon share" value={0.41} fmt="pct1" comparison={0.08} comparisonTitle="in 10 years" />
	`fmt` is a format name or Intl options (format.js). The comparison is green when it goes up,
	or when it goes down with `downIsGood`.
-->
<script>
	import { format } from './format.js';

	/** @typedef {string | Intl.NumberFormatOptions} Fmt */
	/** @type {{title: string, value: number, fmt?: Fmt, suffix?: string, comparison?: number, comparisonFmt?: Fmt, comparisonTitle?: string, downIsGood?: boolean}} */
	let { title, value, fmt = 'num0', suffix = '', comparison, comparisonFmt = fmt, comparisonTitle = '', downIsGood = false } = $props();
	const good = $derived(comparison == null || comparison === 0 ? null : comparison > 0 !== downIsGood);
</script>

<div class="big-value">
	<p class="title">{title}</p>
	<p class="value">{format(value, fmt, { suffix })}</p>
	{#if comparison != null}
		<p class="comparison" class:good={good === true} class:bad={good === false}>
			<span aria-hidden="true">{comparison > 0 ? '▲' : comparison < 0 ? '▼' : '■'}</span>
			{format(comparison, comparisonFmt, { sign: true })}
			<span class="muted">{comparisonTitle}</span>
		</p>
	{/if}
</div>

<style>
	.big-value {
		min-width: 11rem;
	}
	p {
		margin: 0;
	}
	.title {
		color: var(--muted);
		font-size: 0.875rem;
	}
	.value {
		font-size: 1.75rem;
		font-weight: 600;
		line-height: 1.3;
	}
	.comparison {
		font-size: 0.875rem;
	}
	.good {
		color: var(--good);
	}
	.bad {
		color: var(--critical);
	}
	.muted {
		color: var(--muted);
	}
</style>
