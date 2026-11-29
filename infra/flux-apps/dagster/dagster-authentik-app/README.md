# authentik-app-dagster

Authentik **forward-auth** for the Dagster UI. Unlike every other app in this
repo (which use OIDC or a launch-only tile behind the VPN), Dagster OSS has no
login of its own, so this module fronts it with an Authentik proxy provider.

## What it provisions

- `authentik_provider_proxy` (`forward_single` mode) for
  `https://dagster.internal.example.com`
- `authentik_application` "Dagster" bound to that provider
- A dedicated proxy `authentik_outpost` (`dagster-proxy`) assigned to the
  auto-created **Local Kubernetes Cluster** service connection, so Authentik's
  integrated controller deploys `ak-outpost-dagster-proxy` (Deployment +
  Service, port 9000) into the `authentik` namespace.

The Traefik side lives in `flux-apps/dagster/dagster-config/`:
`forward-auth-middleware.yaml` (forwardAuth → the outpost), `outpost-service.yaml`
(ExternalName bridge into the `authentik` namespace), and the `ingress.yaml`
middleware annotation + `/outpost.goauthentik.io` path.

## Verification (this is the novel/risky path — confirm end-to-end)

1. `kubectl -n authentik get deploy,svc | grep ak-outpost-dagster-proxy` — the
   integrated controller should have created both. If absent, the service
   connection lookup or controller RBAC is the issue (see fallback).
2. In the Authentik admin UI → Outposts, `dagster-proxy` should show the
   provider attached and a healthy (green) status.
3. Browse to `https://dagster.internal.example.com` over the VPN — you
   should be redirected to Authentik, then back to the Dagster UI after login.

## Fallback

If the integrated controller does not auto-deploy the outpost (e.g. the
"Local Kubernetes Cluster" connection is named differently or lacks RBAC),
the simplest recovery is the launch-only pattern used by `authentik-app-airflow`
(drop the proxy provider + outpost, keep just `authentik_application` with
`meta_launch_url`) and rely on NetBird VPN gating via the `internalsecure`
entrypoint — then remove the middleware annotation from the Dagster ingress.
