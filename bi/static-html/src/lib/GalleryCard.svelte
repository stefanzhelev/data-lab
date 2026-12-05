<!-- A gallery card on the home page: the page's thumbnail, title, description, its topic as a text
	pill and its stack as icons on the same line (names on hover). -->
<script>
	import { link, thumbnail } from './cards.js';
	import { ordered, tool } from './stack.js';

	/** @type {{title: string, href: string, description?: string, topic?: string, stack?: string[]}} */
	let { title, href, description = '', topic, stack = [] } = $props();
	const image = $derived(thumbnail(href));
	const tools = $derived(ordered(stack).map(tool));
</script>

<article class="card">
	<a href={link(href)} class="thumb" aria-label={title}>
		<img src={image.light} alt="" class="light-only" loading="lazy" />
		<img src={image.dark} alt="" class="dark-only" loading="lazy" />
	</a>
	<div class="body">
		<a href={link(href)} class="title">{title}</a>
		{#if description}<p>{description}</p>{/if}
		<div class="labels">
			{#if topic}<span class="topic">{topic}</span>{/if}
			{#if tools.length}
				<ul aria-label="Built with">
					{#each tools as t (t.name)}
						<li title={t.name}>
							<img src={t.light} alt={t.name} width="20" height="20" class="light-only" />
							<img src={t.dark} alt={t.name} width="20" height="20" class="dark-only" />
						</li>
					{/each}
				</ul>
			{/if}
		</div>
	</div>
</article>

<style>
	.card {
		display: flex;
		flex-direction: column;
		overflow: hidden;
		border: 1px solid var(--border);
		border-radius: 8px;
		background: var(--surface);
		transition: border-color 0.15s;
	}
	.card:hover {
		border-color: var(--accent);
	}
	.thumb {
		display: block;
		aspect-ratio: 16 / 9;
		overflow: hidden;
		border-bottom: 1px solid var(--border);
	}
	.thumb img {
		width: 100%;
		height: 100%;
		object-fit: cover;
		object-position: top;
	}
	.body {
		display: flex;
		flex: 1;
		flex-direction: column;
		gap: 0.5rem;
		padding: 1.25rem;
	}
	.title {
		font-size: 1.125rem;
		font-weight: 600;
		color: var(--text);
		text-decoration: none;
	}
	.card:hover .title {
		color: var(--accent);
	}
	p {
		margin: 0;
		color: var(--muted);
		line-height: 1.4;
	}
	.labels {
		display: flex;
		flex-wrap: wrap;
		gap: 0.5rem;
		margin-top: auto;
		padding-top: 0.5rem;
		font-size: 0.8rem;
	}
	.topic {
		border: 1px solid var(--border);
		border-radius: 999px;
		padding: 0.1rem 0.5rem;
		color: var(--muted);
	}
	.labels {
		align-items: center;
		gap: 0.75rem;
	}
	ul {
		display: flex;
		align-items: center;
		gap: 0.5rem;
		margin: 0;
		padding: 0;
		list-style: none;
	}
	li img {
		width: 20px;
		height: 20px;
		object-fit: contain;
	}
</style>
