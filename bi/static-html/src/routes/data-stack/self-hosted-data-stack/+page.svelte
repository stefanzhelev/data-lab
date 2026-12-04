<script>
	// The Self-Hosted Data Stack: twelve tools for a data platform you run yourself, by layer, with the
	// demo code in infra/ (a read-only copy of the cluster's data platform apps). Counts in "Complexity
	// grows fast" are of infra/flux-apps and infra/flux-clusters as of 3 Dec 2026; recount after copying
	// a new app in.
	import PageTitle from '#lib/PageTitle.svelte';
	import { REPO } from '#lib/cards.js';
	import { tool } from '#lib/stack.js';

	const INFRA = `${REPO}/tree/main/infra`;
	const APPS = `${INFRA}/flux-apps`;

	/** The stack, top to bottom: what a reader sees first, down to what everything runs on. */
	const LAYERS = [
		{ name: 'Build', role: 'writes and changes the code in every layer', keys: ['claude-code'] },
		{ name: 'Serve', role: 'the pages people read', keys: ['html'] },
		{ name: 'Data', role: 'orchestrate, transform, store', keys: ['dagster', 'dbt', 'ducklake'] },
		{ name: 'Access', role: 'who gets in, and with what secrets', keys: ['authentik', 'headscale', 'vault'] },
		{ name: 'Supply', role: 'where code and images live', keys: ['forgejo', 'harbor'] },
		{ name: 'Platform', role: 'runs and reconciles everything', keys: ['kubernetes', 'fluxcd'] }
	];

	/** The one-app walk-through: Dagster's folders in the order they reconcile. */
	const DAGSTER = [
		{ dir: 'dagster-vault-secrets', what: 'OpenTofu generates the Postgres password once and writes it to Vault.' },
		{ dir: 'dagster-database', what: 'OpenTofu creates the role and database on the shared CloudNativePG cluster with that password.' },
		{ dir: 'dagster-docker-registry', what: 'OpenTofu creates a Harbor project and robot accounts, and puts the push credentials in Forgejo Actions secrets.' },
		{ dir: 'dagster-external-secrets', what: 'External Secrets turns the Vault entries into Kubernetes Secrets: the database password and the image pull secret.' },
		{ dir: 'dagster-authentik-app', what: 'OpenTofu registers Dagster in Authentik: a proxy provider and an outpost, since Dagster OSS has no login.' },
		{ dir: 'dagster-config', what: 'Flux installs the Helm chart, with an internal-only ingress and Authentik forward-auth in front of it.' }
	];

	/** Counted in infra/ (see the note at the top). */
	const COUNTS = [
		{ n: '21', what: 'data apps in the copy', note: 'and the platform apps they need (Vault, Authentik, Harbor, Forgejo…) are not in it' },
		{ n: '472', what: 'files', note: 'about 30,700 lines of YAML and OpenTofu' },
		{ n: '69', what: 'Flux Kustomizations', note: 'ordered in sync waves with dependsOn' },
		{ n: '107', what: 'ExternalSecrets', note: 'each one a Vault path that has to exist first' },
		{ n: '50', what: 'OpenTofu modules', note: 'run in the cluster by tofu-controller' },
		{ n: '26', what: 'files for Dagster alone', note: '1,336 lines before one asset runs' }
	];
</script>

<PageTitle />

<p class="lede">
	<strong>A data platform you own end to end.</strong> Twelve open tools cover the whole path, from a commit to a chart on a page:
	where code and images live, who can log in, where secrets are kept, how pipelines run and where the data sits. Each one replaces
	a managed service with something you run yourself. The demo code is the
	<a href={INFRA} target="_blank" rel="noopener">infra folder</a> of this repo: the data platform part of a real cluster, copied
	out to read.
</p>

<aside class="callout">
	<strong>Kubernetes makes this possible, and it makes it big, fast.</strong>
	Every tool here is one Helm chart away. Then each one needs a database, a secret, a login, an image registry and an order in
	which to start, and the YAML grows faster than the number of apps. Read <a href="#complexity">Complexity grows fast</a> before
	you start; for a handful of pipelines, a single VM and a cron job may be all you need.
</aside>

<figure class="layers" data-thumbnail aria-label="The stack by layer">
	{#each LAYERS as layer (layer.name)}
		<div class="layer">
			<div class="layer-name">{layer.name}<span>{layer.role}</span></div>
			<ul>
				{#each layer.keys as key (key)}
					{@const t = tool(key)}
					<li>
						<a href="#{key}">
							<img src={t.light} alt="" width="28" height="28" class="light-only" />
							<img src={t.dark} alt="" width="28" height="28" class="dark-only" />
							{t.name}
						</a>
					</li>
				{/each}
			</ul>
		</div>
	{/each}
</figure>

<h2>Platform</h2>

<h3 id="kubernetes" class="tool"><img src={tool('kubernetes').light} alt="" width="28" height="28" />Kubernetes</h3>
<p>
	The common runtime for everything else. The cluster in the demo runs Talos Linux, and apps choose where they run with a
	<code>node-role</code> label, so stateful services that need high availability, like Postgres and Vault, are kept apart from
	the rest (<a href="{INFRA}/flux-clusters/dev/cluster.yaml" target="_blank" rel="noopener">cluster.yaml</a>).
</p>
<p>
	What Kubernetes buys you is one way to deploy, restart, schedule, network and expose any service, and an API that other tools can
	drive. That API is what makes the rest of this list declarative.
</p>

<h3 id="fluxcd" class="tool"><img src={tool('fluxcd').light} alt="" width="28" height="28" />FluxCD</h3>
<p>
	GitOps: the cluster pulls its desired state from a Git branch and keeps applying it. Nothing is deployed with
	<code>kubectl apply</code> from a laptop; a merge is a deploy, and a revert is a rollback. Flux installs Helm charts
	(<code>HelmRelease</code>), applies folders of manifests (<code>Kustomization</code>) and, through tofu-controller, runs
	OpenTofu modules (<code>Terraform</code>) for the things that are not Kubernetes objects: Postgres roles, Vault entries, Harbor
	projects, Authentik apps.
</p>
<p>
	Order matters. <a href="{INFRA}/flux-clusters/dev/apps/apps.yaml" target="_blank" rel="noopener">apps.yaml</a> groups the
	Kustomizations in sync waves and chains them with <code>dependsOn</code>: operators and CRDs before the clusters that use them,
	Authentik before the apps that register in it, a database before the app that connects to it.
</p>

<h2>Supply chain</h2>

<h3 id="forgejo" class="tool"><img src={tool('forgejo').light} alt="" width="28" height="28" />Forgejo</h3>
<p>
	A self-hosted Git forge with pull requests, issues and Actions runners that read GitHub Actions workflows. The pipelines' code
	lives there, and its runners build their images. (In the demo, Flux itself syncs from a GitHub repository; it can point at Forgejo
	the same way.) OpenTofu writes repository secrets into it, so a workflow that
	builds an image gets its registry credentials without anyone copying a token by hand
	(<a href="{APPS}/dagster/dagster-docker-registry" target="_blank" rel="noopener">dagster-docker-registry</a>).
</p>

<h3 id="harbor" class="tool"><img src={tool('harbor').light} alt="" width="28" height="28" />Harbor</h3>
<p>
	The container registry. Each app that ships its own image (Dagster's user code, Evidence, marimo and two more) gets a Harbor project and two
	robot accounts, push-only for CI and pull-only for the cluster, created by OpenTofu and stored in Vault. Harbor adds what a plain
	registry lacks: vulnerability scanning, retention rules and per-project access.
</p>

<h2>Access and secrets</h2>

<h3 id="authentik" class="tool"><img src={tool('authentik').light} alt="" width="28" height="28" />Authentik</h3>
<p>
	One login for every app. Apps that speak OIDC (Lightdash, marimo) get an OIDC provider; apps with no login of their own get a
	proxy, and the rest a tile on the Authentik dashboard behind the VPN. Dagster OSS is the second kind: Traefik sends every request to an Authentik outpost first, and only
	signed-in users reach the UI (<a href="{APPS}/dagster/dagster-authentik-app" target="_blank" rel="noopener">dagster-authentik-app</a>).
	Eleven of the 21 apps register themselves in Authentik this way, from code.
</p>

<h3 id="headscale" class="tool"><img src={tool('headscale').light} alt="" width="28" height="28" />Headscale</h3>
<p>
	An open-source control server for Tailscale clients: a private WireGuard network you run yourself. The internal tools are not on
	the public load balancer at all. Their ingresses use an internal entrypoint that is only reachable from inside the VPN, so
	Dagster, dbt docs and the notebooks are invisible to the internet, and Authentik is a second door rather than the only one.
</p>

<h3 id="vault" class="tool"><img src={tool('vault').light} alt="" width="28" height="28" />Vault</h3>
<p>
	Where every credential lives. OpenTofu generates passwords and writes them to Vault; External Secrets reads them and renders
	Kubernetes Secrets in the namespace that needs them. No secret is in Git, which is why the infra folder can be public: 107
	ExternalSecrets in the copy, and not one value. The cost is a bootstrap step: Vault has to be initialised and unsealed before
	anything that depends on it, which is most things (<a href="{INFRA}/flux-clusters/dev/cluster-create.sh" target="_blank" rel="noopener">cluster-create.sh</a>,
	step 3).
</p>

<h2>Data</h2>

<h3 id="dagster" class="tool"><img src={tool('dagster').light} alt="" width="28" height="28" />Dagster</h3>
<p>
	The orchestrator. It models pipelines as assets (tables, files) rather than tasks, so it knows what depends on what and what is
	stale. On the cluster it is a Helm chart with its run history in the shared Postgres and the pipeline code in an image from Harbor.
	The European AI adoption page on this site is built by a Dagster job that caches the raw data, then runs dbt into a DuckLake.
</p>

<h3 id="dbt" class="tool"><img src={tool('dbt').light} alt="" width="28" height="28" />dbt</h3>
<p>
	The transformations: SQL models in Git, with tests and documentation next to them, run in dependency order. Here dbt runs on
	DuckDB, so a model is a query over Parquet or a lake table, and the same project runs on a laptop, in CI and on the cluster.
	Every dashboard on this site with dbt in its stack reads the marts of a dbt project in
	<a href="{REPO}/tree/main/dbt" target="_blank" rel="noopener">dbt/</a>.
</p>

<h3 id="ducklake" class="tool"><img src={tool('ducklake').light} alt="" width="28" height="28" />DuckLake</h3>
<p>
	A lakehouse format with the catalog in a SQL database instead of in metadata files: tables, snapshots and schema changes are rows
	in Postgres, the data is Parquet in object storage. It is a DuckDB extension, not a server, so there is nothing to run. Setting
	it up on the cluster is a database, a bucket and a Job that attaches the lake once and checks it can write and read back
	(<a href="{APPS}/ducklake/ducklake-config/init-job.yaml" target="_blank" rel="noopener">init-job.yaml</a>). One rule from that
	file: pin the same DuckDB version in every client, because a newer extension can migrate the catalog and lock older ones out.
</p>

<h2>Serve and build</h2>

<h3 id="html" class="tool"><img src={tool('html').light} alt="" width="28" height="28" />Static HTML</h3>
<p>
	The last mile is files. SQL runs at build time and writes small JSON files, and the pages are prerendered HTML with ECharts.
	There is no BI server to run, patch or log in to, and any web server or CDN can host the result. This site is built that way; the
	<a href="../static-bi/">Static BI as Code</a> comparison measures it against Evidence, Observable and marimo.
</p>

<h3 id="claude-code" class="tool"><img src={tool('claude-code').light} alt="" width="28" height="28" />Claude Code</h3>
<p>
	The agent that writes and changes it. A stack that is all text (manifests, OpenTofu, SQL, Svelte) is one an agent can read
	whole, change, and check from a terminal: <code>flux</code>, <code>kubectl</code>, <code>tofu plan</code>, <code>dbt build</code>
	and a site build all run there. The comments in the infra folder are written for the next reader, human or agent: why a value is
	what it is, and what breaks if it changes. That is what keeps a large repository workable.
</p>

<h2>One app, end to end</h2>
<p>
	What it takes to add Dagster to the cluster. The folders reconcile in this order
	(<a href="{APPS}/dagster" target="_blank" rel="noopener">flux-apps/dagster</a>), and each step depends on the one before it:
</p>
<ol class="steps">
	{#each DAGSTER as step (step.dir)}
		<li><a href="{APPS}/dagster/{step.dir}" target="_blank" rel="noopener"><code>{step.dir}</code></a> {step.what}</li>
	{/each}
</ol>
<p>
	Five of the twelve tools take part in deploying one orchestrator, before it runs a single asset. Every other app in the folder
	follows the same pattern, which is what makes it repeatable, and also what makes it large.
</p>

<h2 id="complexity">Complexity grows fast</h2>
<p>
	A Helm chart installs an app. Running it well takes the rest: a database role, a secret in Vault and its ExternalSecret, an
	Authentik app, a Harbor project, an ingress, a node to land on, and a place in the dependency order. Multiply by the number of
	apps:
</p>
<div class="counts">
	{#each COUNTS as c (c.what)}
		<div class="count">
			<strong>{c.n}</strong>
			<span class="what">{c.what}</span>
			<span class="note">{c.note}</span>
		</div>
	{/each}
</div>
<p>The cost shows up in a few places:</p>
<ul class="list">
	<li>
		<strong>Bootstrap order.</strong> Vault needs storage and a manual unseal, and almost every app needs Vault. A cluster rebuilt
		from scratch has to come up in the right order, and the create script exists because it does not do that on its own.
	</li>
	<li>
		<strong>Upgrades are yours.</strong> Twenty-odd charts, each with its own release cycle, CRD changes and breaking values.
		Version ranges like <code>&gt;=1.9.0 &lt;2.0.0</code> save work until a minor release changes a default.
	</li>
	<li>
		<strong>Failures cross layers.</strong> A page that does not load can be DNS, a certificate, the VPN, the forward-auth outpost,
		an expired robot token or a pod on a full node. Debugging needs the whole picture.
	</li>
	<li>
		<strong>State is the hard part.</strong> Postgres, Vault and the object store need backups that are restored and tested, not just
		taken. The ClickHouse folder alone has separate backup, restore and validation apps.
	</li>
</ul>

<h2>Starting smaller</h2>
<p>
	Most of the value is in the top half of the stack, and it does not need the bottom half. The public pages on this site use the
	same dbt projects, Dagster job and DuckLake, but run on managed pieces: the job on a GitHub Actions runner, the lake catalog in
	Neon Postgres, the files in a Hugging Face bucket, the site on Cloudflare Pages. Moving onto the cluster later changes where things
	run, not how they are written. A reasonable order:
</p>
<ol class="list">
	<li><strong>dbt on DuckDB, and static HTML.</strong> A laptop and a static host. This already gives you tested SQL in Git and pages anyone can open.</li>
	<li><strong>Dagster and DuckLake</strong> when there are schedules and more than one pipeline, still on managed Postgres and object storage.</li>
	<li>
		<strong>Kubernetes, Flux, Vault, Authentik, Headscale, Forgejo and Harbor</strong> when you need private data, many users or
		data that must stay on your own servers, and someone has time to run them.
	</li>
</ol>

<h2>Method and caveats</h2>
<ul class="list">
	<li>
		The infra folder is a copy for reading, not for applying: no cluster reconciles from this repo. Names, domains and buckets are
		placeholders, and the platform apps (Vault, Authentik, Harbor, Forgejo, the VPN) were not copied, so their own configuration is
		described here rather than linked.
	</li>
	<li>Counts are of <code>infra/flux-apps</code> and <code>infra/flux-clusters</code> on 3 December 2026.</li>
	<li>The author runs this cluster; read the trade-offs as experience from one setup, not a benchmark.</li>
</ul>

<style>
	.lede {
		font-size: 1.05rem;
		max-width: 48rem;
	}
	p,
	.list li,
	.steps li {
		max-width: 48rem;
	}
	.callout {
		margin: 1.25rem 0;
		padding: 0.9rem 1.1rem;
		border: 1px solid var(--border);
		border-left: 3px solid var(--accent);
		border-radius: 8px;
		background: var(--surface);
		max-width: 48rem;
	}
	.callout strong {
		display: block;
		margin-bottom: 0.25rem;
	}
	.layers {
		margin: 1.5rem 0 2rem;
		padding: 0.5rem;
		border: 1px solid var(--border);
		border-radius: 10px;
		background: var(--surface);
		display: grid;
		gap: 0.5rem;
	}
	.layer {
		display: grid;
		grid-template-columns: 11rem 1fr;
		align-items: center;
		gap: 0.5rem 1rem;
		padding: 0.6rem 0.8rem;
		border: 1px solid var(--border);
		border-radius: 8px;
	}
	.layer-name {
		font-weight: 600;
	}
	.layer-name span {
		display: block;
		font-weight: 400;
		font-size: 0.8rem;
		color: var(--muted);
	}
	.layers ul {
		display: flex;
		flex-wrap: wrap;
		gap: 0.5rem 1.25rem;
		margin: 0;
		padding: 0;
		list-style: none;
	}
	.layers a {
		display: inline-flex;
		align-items: center;
		gap: 0.5rem;
		color: var(--text);
		text-decoration: none;
		font-weight: 500;
	}
	.layers a:hover {
		color: var(--accent);
	}
	img {
		flex-shrink: 0;
		object-fit: contain;
	}
	h3.tool {
		display: flex;
		align-items: center;
		gap: 0.6rem;
		margin: 1.75rem 0 0.4rem;
		font-size: 1.1rem;
		scroll-margin-top: 4.5rem;
	}
	h2[id] {
		scroll-margin-top: 4.5rem;
	}
	.steps li,
	.list li {
		margin-bottom: 0.45rem;
	}
	.counts {
		display: grid;
		grid-template-columns: repeat(auto-fill, minmax(13rem, 1fr));
		gap: 0.75rem;
		margin: 1rem 0 1.25rem;
	}
	.count {
		padding: 0.8rem 1rem;
		border: 1px solid var(--border);
		border-radius: 8px;
		background: var(--surface);
	}
	.count strong {
		display: block;
		font-size: 1.6rem;
		line-height: 1.2;
		font-variant-numeric: tabular-nums;
	}
	.count .what {
		display: block;
		font-weight: 600;
	}
	.count .note {
		display: block;
		margin-top: 0.2rem;
		font-size: 0.82rem;
		color: var(--muted);
	}
	@media (max-width: 40rem) {
		.layer {
			grid-template-columns: 1fr;
		}
	}
</style>
