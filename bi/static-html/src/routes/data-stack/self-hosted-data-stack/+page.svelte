<script>
	// The Self-Hosted Data Stack: twelve tools for a data platform you run yourself, following a change from
	// commit to chart, with the demo code in infra/ (a read-only copy of the cluster's data platform apps).
	// Counts in "Complexity grows fast" are of infra/flux-apps and infra/flux-clusters as of 3 Dec 2026;
	// recount after copying a new app in.
	import PageTitle from '#lib/PageTitle.svelte';
	import { REPO } from '#lib/cards.js';
	import { tool } from '#lib/stack.js';

	const INFRA = `${REPO}/tree/main/infra`;
	const APPS = `${INFRA}/flux-apps`;

	/** The six parts of the journey, from writing code to serving the result. */
	const LAYERS = [
		{ name: 'Build', role: 'Write and change code across the stack', keys: ['claude-code'] },
		{ name: 'Supply', role: 'Store code and container images', keys: ['forgejo', 'harbor'] },
		{ name: 'Access', role: 'Manage logins, private network access and secrets', keys: ['authentik', 'headscale', 'vault'] },
		{ name: 'Data', role: 'Orchestrate pipelines, transform data and store tables', keys: ['dagster', 'dbt', 'ducklake'] },
		{ name: 'Serve', role: 'Publish the pages people read', keys: ['html'] },
		{ name: 'Platform', role: 'Run services and reconcile their desired state', keys: ['kubernetes', 'fluxcd'] }
	];

	/** The one-app walk-through: Dagster's folders in the order they reconcile. */
	const DAGSTER = [
		{ dir: 'dagster-vault-secrets', what: 'OpenTofu generates the Postgres password once and stores it in Vault.' },
		{ dir: 'dagster-database', what: 'OpenTofu creates the database and role on the shared CloudNativePG cluster, using that password.' },
		{ dir: 'dagster-docker-registry', what: 'OpenTofu creates a Harbor project and robot accounts, then puts the push credentials in Forgejo Actions secrets.' },
		{ dir: 'dagster-external-secrets', what: 'External Secrets turns the Vault entries into Kubernetes Secrets: the database password and the image pull secret.' },
		{ dir: 'dagster-authentik-app', what: 'OpenTofu registers Dagster in Authentik with a proxy provider and an outpost, because Dagster OSS has no built-in login.' },
		{ dir: 'dagster-config', what: 'Flux installs the Helm chart with an internal-only ingress and Authentik forward authentication in front of it.' }
	];

	/** Counted in infra/ (see the note at the top). */
	const COUNTS = [
		{ n: '21', what: 'data applications in the copy', note: 'excluding platform apps such as Vault, Authentik, Harbor and Forgejo' },
		{ n: '472', what: 'files', note: 'about 30,700 lines of YAML and OpenTofu' },
		{ n: '69', what: 'Flux Kustomizations', note: 'ordered in sync waves with dependsOn' },
		{ n: '107', what: 'ExternalSecrets', note: 'each requiring a Vault path to exist first' },
		{ n: '50', what: 'OpenTofu modules', note: 'run in the cluster by tofu-controller' },
		{ n: '26', what: 'files for Dagster alone', note: '1,336 lines required before one Dagster asset runs' }
	];
</script>

<PageTitle />

<p class="lede">
	A code change can travel a surprisingly long way before it becomes a chart on a page. It might begin in a Git repository, pass
	through a build runner and a container registry, run as a scheduled data pipeline, write to a lakehouse, and finish as a static
	site served to readers.
</p>
<p>
	This article follows that journey through a self-hosted data stack running on Kubernetes. Twelve open tools cover the path:
	Forgejo and Harbor hold code and images; Authentik, Headscale and Vault handle access and secrets; Dagster and dbt run the data
	work; DuckLake stores the results; and Kubernetes with FluxCD runs and reconciles the platform. Claude Code helps write and change
	the configuration, while static HTML serves the finished pages.
</p>
<p>
	The appeal is control. You can decide where your code, credentials and data live, and describe much of the platform as code that
	can be reviewed and reproduced. The trade-off is that you take responsibility for operating all of it: provisioning, upgrades,
	access, backups, recovery and the connections between services.
</p>
<p>
	That trade-off is worthwhile when you need the control, privacy or flexibility of a platform you run yourself—and have the people
	and time to maintain it. For a small number of pipelines, a laptop or a single VM with a scheduled job may be a better fit.
</p>

<aside class="callout">
	<strong>Kubernetes makes a stack like this possible. It also makes it easy to add more moving parts than you need.</strong>
	Every tool may be only one Helm chart away, but a working installation still needs databases, secrets, logins, container images
	and a safe order of operations. The configuration grows quickly as each service is connected to the rest. Read on for what the
	stack provides, <a href="#one-app">how one application gets deployed</a>, and
	<a href="#complexity">where the complexity begins to outweigh the benefits</a>.
</aside>

<h2>Following the work through the stack</h2>
<p>The tools fit into six parts of the journey, from writing code to serving the result:</p>

<figure class="layers" data-thumbnail aria-label="The stack in six parts">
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
	Kubernetes is the shared runtime for the rest of the stack. The demo cluster runs Talos Linux. Applications use
	<code>node-role</code> labels to choose where they run, so stateful services that need high availability, such as Postgres and
	Vault, can be kept separate from other workloads
	(<a href="{INFRA}/flux-clusters/dev/cluster.yaml" target="_blank" rel="noopener">cluster.yaml</a>).
</p>
<p>
	Kubernetes provides a common way to deploy, restart, schedule, network and expose services. It also gives other tools an API for
	managing them. That API is what makes it possible to describe the rest of the platform declaratively.
</p>

<h3 id="fluxcd" class="tool"><img src={tool('fluxcd').light} alt="" width="28" height="28" />FluxCD</h3>
<p>
	FluxCD applies GitOps to the cluster: it reads the desired state from a Git branch and continually works to make the cluster match
	it. Deployments don’t come from running <code>kubectl apply</code> on a laptop. A merge changes what Flux applies; reverting that
	change restores the previous desired state.
</p>
<p>
	Flux installs Helm charts through <code>HelmRelease</code> resources, applies groups of manifests through
	<code>Kustomization</code> resources and, through tofu-controller, runs OpenTofu modules for infrastructure that isn’t a
	Kubernetes object. Those modules can create Postgres roles, Vault entries, Harbor projects and Authentik applications.
</p>
<p>
	The order matters. <a href="{INFRA}/flux-clusters/dev/apps/apps.yaml" target="_blank" rel="noopener">apps.yaml</a> groups
	Kustomizations into sync waves and links them with <code>dependsOn</code>. Operators and custom resource definitions must be ready
	before the clusters that use them. Authentik must be available before applications register with it. A database must exist before
	its application connects to it.
</p>

<h2>Supply chain</h2>

<h3 id="forgejo" class="tool"><img src={tool('forgejo').light} alt="" width="28" height="28" />Forgejo</h3>
<p>
	Forgejo is a self-hosted Git forge with pull requests, issues and Actions runners that can run GitHub Actions workflows. The
	pipeline code lives there, and its runners build the container images.
</p>
<p>
	In this demo, Flux syncs from a GitHub repository. It could be pointed at Forgejo in the same way. OpenTofu also writes repository
	secrets to Forgejo, so a workflow can access its registry credentials without anyone copying a token by hand
	(<a href="{APPS}/dagster/dagster-docker-registry" target="_blank" rel="noopener">dagster-docker-registry</a>).
</p>

<h3 id="harbor" class="tool"><img src={tool('harbor').light} alt="" width="28" height="28" />Harbor</h3>
<p>
	Harbor is the container registry. Applications that build their own images—Dagster’s user code, Evidence, marimo and two
	others—get a Harbor project and two robot accounts. One account can push images from CI; the other can pull images into the
	cluster. OpenTofu creates the accounts, and their credentials are stored in Vault.
</p>
<p>
	Harbor adds features that a plain registry lacks, including vulnerability scanning, retention rules and access controls for
	individual projects.
</p>

<h2>Access and secrets</h2>

<h3 id="authentik" class="tool"><img src={tool('authentik').light} alt="" width="28" height="28" />Authentik</h3>
<p>
	Authentik gives users one login for the applications in the stack. Apps that support OpenID Connect (OIDC), such as Lightdash and
	marimo, get an OIDC provider. Apps without their own login can sit behind an Authentik proxy. Other tools appear as tiles on the
	Authentik dashboard and are accessible only through the VPN.
</p>
<p>
	Dagster OSS is protected by the proxy. Traefik sends every request through an Authentik outpost first, so only signed-in users can
	reach the interface (<a href="{APPS}/dagster/dagster-authentik-app" target="_blank" rel="noopener">dagster-authentik-app</a>). In
	total, 11 of the 21 applications register themselves in Authentik through configuration in the repository.
</p>

<h3 id="headscale" class="tool"><img src={tool('headscale').light} alt="" width="28" height="28" />Headscale</h3>
<p>
	Headscale is an open-source control server for Tailscale clients. It provides a private WireGuard network that you operate
	yourself.
</p>
<p>
	The internal tools aren’t exposed through the public load balancer. Their ingresses use an internal entry point that is reachable
	only from inside the VPN. Dagster, dbt documentation and the notebooks are therefore invisible to the public internet. Authentik
	adds a second layer of access control; it isn’t the only barrier.
</p>

<h3 id="vault" class="tool"><img src={tool('vault').light} alt="" width="28" height="28" />Vault</h3>
<p>
	Vault is where the stack’s credentials live. OpenTofu generates passwords and writes them to Vault. External Secrets reads the
	values and creates Kubernetes Secrets in the namespaces that need them.
</p>
<p>
	No secret value is committed to Git. That’s why the copied <a href={INFRA} target="_blank" rel="noopener">infra folder</a> can be
	public: its 107 ExternalSecrets refer to Vault paths, but contain none of the secret values.
</p>
<p>
	The arrangement has a bootstrap cost. Vault must be initialized and manually unsealed before most of the services that depend on
	it can start. The cluster creation script handles this step
	(<a href="{INFRA}/flux-clusters/dev/cluster-create.sh" target="_blank" rel="noopener">cluster-create.sh</a>, step 3).
</p>

<h2>Data</h2>

<h3 id="dagster" class="tool"><img src={tool('dagster').light} alt="" width="28" height="28" />Dagster</h3>
<p>
	Dagster orchestrates the data work. It models pipelines as assets—such as tables and files—rather than as a list of tasks. That
	makes dependencies visible and helps identify which outputs are stale.
</p>
<p>
	In this cluster, Dagster runs from a Helm chart, stores its run history in shared Postgres, and loads pipeline code from an image
	in Harbor. One Dagster job builds the European AI adoption page on this site: it caches the raw data, then uses dbt to transform it
	into DuckLake.
</p>

<h3 id="dbt" class="tool"><img src={tool('dbt').light} alt="" width="28" height="28" />dbt</h3>
<p>
	dbt defines transformations as SQL models in Git, with tests and documentation alongside them. It runs the models in dependency
	order.
</p>
<p>
	Here, dbt runs on DuckDB. A model can query Parquet files or tables in a lake, and the same project can run on a laptop, in CI or
	on the cluster. Every dashboard on this site that includes dbt in its stack reads from the marts in the
	<a href="{REPO}/tree/main/dbt" target="_blank" rel="noopener">dbt/</a> project.
</p>

<h3 id="ducklake" class="tool"><img src={tool('ducklake').light} alt="" width="28" height="28" />DuckLake</h3>
<p>
	DuckLake is a lakehouse format that keeps its catalog in a SQL database instead of in metadata files. Table definitions, snapshots
	and schema changes are stored as rows in Postgres; the underlying data is stored as Parquet in object storage.
</p>
<p>
	DuckLake is a DuckDB extension, not a server, so there’s no service to run. In this cluster, setup consists of a database, a
	bucket and a Job that attaches the lake and checks that it can write data and read it back
	(<a href="{APPS}/ducklake/ducklake-config/init-job.yaml" target="_blank" rel="noopener">init-job.yaml</a>).
</p>
<p>
	There’s one important rule in that setup: pin the same DuckDB version in every client. A newer extension can migrate the catalog
	in a way that prevents older clients from using it.
</p>

<h2>Serve and build</h2>

<h3 id="html" class="tool"><img src={tool('html').light} alt="" width="28" height="28" />Static HTML</h3>
<p>
	The last step is serving files. SQL runs at build time and writes small JSON files. The pages are prerendered as HTML and use
	ECharts for their visualizations.
</p>
<p>
	There’s no BI server to run, patch or log in to. Any web server or CDN can host the finished site. This site is built that way,
	and the <a href="../static-bi/">Static BI as Code</a> comparison evaluates that approach alongside Evidence, Observable and marimo.
</p>

<h3 id="claude-code" class="tool"><img src={tool('claude-code').light} alt="" width="28" height="28" />Claude Code</h3>
<p>
	Claude Code helps write and change the stack. Because the configuration is text—manifests, OpenTofu, SQL and Svelte—an agent can
	read it, make changes and run checks from a terminal. Those checks include <code>flux</code>, <code>kubectl</code>,
	<code>tofu plan</code>, <code>dbt build</code> and a site build.
</p>
<p>
	The comments in the infra folder are written for the next person or agent who reads the code. They explain why a value is set as
	it is and what could break if it changes. That context helps make a large repository workable for both people and coding agents.
</p>

<h2 id="one-app">One application, end to end</h2>
<p>
	Here’s what it takes to add Dagster to the cluster. Its folders reconcile in sequence under
	<a href="{APPS}/dagster" target="_blank" rel="noopener">flux-apps/dagster</a>, with each step depending on the one before it:
</p>
<ol class="steps">
	{#each DAGSTER as step (step.dir)}
		<li><a href="{APPS}/dagster/{step.dir}" target="_blank" rel="noopener"><code>{step.dir}</code></a> — {step.what}</li>
	{/each}
</ol>
<p>
	Five of the twelve tools take part in deploying one orchestrator, before it runs a single asset. Every other application in the
	folder follows the same pattern. That consistency makes deployments repeatable, and it also makes the setup large.
</p>

<h2 id="complexity">Complexity grows fast</h2>
<p>
	A Helm chart gets an application installed. Running it well requires the connections around it: a database role, a secret in
	Vault and its ExternalSecret, an Authentik application, a Harbor project, an ingress, a suitable node and a place in the deployment
	order.
</p>
<p>Multiply those requirements across the applications in the stack:</p>
<div class="counts">
	{#each COUNTS as c (c.what)}
		<div class="count">
			<strong>{c.n}</strong>
			<span class="what">{c.what}</span>
			<span class="note">{c.note}</span>
		</div>
	{/each}
</div>
<p>The cost shows up in several ways:</p>
<ul class="list">
	<li>
		<strong>Bootstrap order.</strong> Vault needs storage and a manual unseal, while almost every application depends on it.
		Rebuilding the cluster requires bringing things up in the right order. The creation script exists because the cluster doesn’t
		do that by itself.
	</li>
	<li>
		<strong>Upgrades are your responsibility.</strong> More than twenty charts each have their own release cycle, custom resource
		definition changes and breaking configuration updates. Version ranges such as <code>&gt;=1.9.0 &lt;2.0.0</code> save
		maintenance until a minor release changes a default.
	</li>
	<li>
		<strong>Failures cross layers.</strong> A page that won’t load could be affected by DNS, a certificate, the VPN, the
		forward-auth outpost, an expired robot token or a pod on a full node. Troubleshooting requires understanding how the layers fit
		together.
	</li>
	<li>
		<strong>State needs careful handling.</strong> Postgres, Vault and the object store need backups that are restored and tested,
		not merely created. Even the ClickHouse folder has separate backup, restore and validation applications.
	</li>
</ul>

<h2>Method and caveats</h2>
<ul class="list">
	<li>
		The <a href={INFRA} target="_blank" rel="noopener">infra folder</a> is a copy for reading, not for applying. No cluster
		reconciles from this repository. Names, domains and bucket names are placeholders. The platform applications—Vault, Authentik,
		Harbor, Forgejo and the VPN—weren’t copied, so their configurations are described here rather than linked.
	</li>
	<li>The counts come from <code>infra/flux-apps</code> and <code>infra/flux-clusters</code> as of 3 December 2026.</li>
	<li>
		I run this cluster, so the trade-offs described here come from one setup and my experience operating it. Treat them as a
		practical account, not a benchmark.
	</li>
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
