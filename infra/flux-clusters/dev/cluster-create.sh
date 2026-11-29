#!/usr/bin/env bash
#
# cluster-create.sh — bootstrap the dev cluster from scratch
#
# Five steps:
#   1. tofu apply hcloud module               (provision Hetzner cluster + LBs)
#   2. flux bootstrap                          (install Flux, point at this repo)
#   3. activate Vault from the dev machine     (init + unseal + operator creds)
#   4. tofu apply vault module                 (populate human-managed secrets)
#   5. wait for full Flux reconciliation       (every Kustomization Ready=True)
#
# Required environment variables:
#   GIT_TOKEN              - GitHub PAT with repo scope, used by flux bootstrap
#   AWS_ACCESS_KEY_ID      - Cloudflare R2 access key (state backend for both
#   AWS_SECRET_ACCESS_KEY    tofu modules)
#
# Optional environment variables:
#   GIT_URL                - default: https://github.com/example-org/data-lab
#   FLUX_BRANCH            - default: dev
#
# Required CLI tools: tofu, flux, kubectl, talosctl, jq
#
# This script is idempotent — re-running it on an existing cluster is safe.
# tofu apply is naturally idempotent, flux bootstrap detects existing flux-system
# and updates in place, the Vault activation step short-circuits when Vault is
# already initialized, and the vault tofu module overwrites existing KV entries
# with the current tfvars values.
#
# Shared helpers come from:
#   flux-clusters/common/functions.sh         (require_command, require_vars,
#                                              wait_for_vault_pods,
#                                              wait_for_flux_kustomization, ...)
#   flux-clusters/common/vault/vault-helpers.sh (vault_pod_initialized,
#                                                vault_unseal_all_pods,
#                                                vault_enable_kv_v2, ...)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
COMMON_DIR="$REPO_ROOT/flux-clusters/common"

# Source shared helpers
# shellcheck source=../common/functions.sh
source "$COMMON_DIR/functions.sh"
# shellcheck source=../common/vault/vault-helpers.sh
source "$COMMON_DIR/vault/vault-helpers.sh"

CLUSTER_NAME="dev"
HCLOUD_TF_DIR="$SCRIPT_DIR/terraform/hcloud"
VAULT_TF_DIR="$SCRIPT_DIR/terraform/vault"
KUBECONFIG_PATH="$HCLOUD_TF_DIR/kubeconfig"
TALOSCONFIG_PATH="$HCLOUD_TF_DIR/talosconfig"

VAULT_NAMESPACE="vault"
VAULT_INIT_KEYS_SECRET="vault-init-keys"
VAULT_INIT_BACKUP_FILE="$SCRIPT_DIR/.vault-init.json"

GIT_URL="${GIT_URL:-https://github.com/example-org/data-lab}"
FLUX_BRANCH="${FLUX_BRANCH:-dev}"
FLUX_PATH="./infra/flux-clusters/dev"

# ----------------------------------------------------------------------------
# Local helpers (cluster-create.sh-specific)
# ----------------------------------------------------------------------------

step_header() {
  echo
  echo "============================================================"
  echo "$1"
  echo "============================================================"
}

require_tfvars() {
  local dir=$1
  local file="$dir/terraform.tfvars"
  if [[ ! -f "$file" ]]; then
    echo "ERROR: $file not found" >&2
    echo "       Create it before running this script." >&2
    exit 1
  fi
  if grep -v '^\s*#' "$file" | grep -q "REPLACE_ME"; then
    echo "ERROR: $file still contains REPLACE_ME placeholders." >&2
    echo "       Fill in real values before re-running." >&2
    exit 1
  fi
}

# ----------------------------------------------------------------------------
# Pre-flight
# ----------------------------------------------------------------------------

preflight() {
  step_header "Pre-flight checks"

  require_command tofu
  require_command flux
  require_command kubectl
  require_command talosctl
  require_command jq

  require_vars GIT_TOKEN AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY

  require_tfvars "$HCLOUD_TF_DIR"
  require_tfvars "$VAULT_TF_DIR"

  echo "OK — all required tools, env vars, and tfvars files present."
  echo "  GIT_URL:     $GIT_URL"
  echo "  FLUX_BRANCH: $FLUX_BRANCH"
  echo "  FLUX_PATH:   $FLUX_PATH"
}

# ----------------------------------------------------------------------------
# Step 1: provision Hetzner infrastructure (cluster + LBs)
# ----------------------------------------------------------------------------

step1_hcloud_apply() {
  step_header "Step 1/5: tofu apply Hetzner infrastructure"

  (
    cd "$HCLOUD_TF_DIR"
    tofu init -input=false
    tofu apply -auto-approve -input=false
  )

  if [[ ! -f "$KUBECONFIG_PATH" ]]; then
    echo "ERROR: kubeconfig was not generated at $KUBECONFIG_PATH" >&2
    exit 1
  fi
  if [[ ! -f "$TALOSCONFIG_PATH" ]]; then
    echo "ERROR: talosconfig was not generated at $TALOSCONFIG_PATH" >&2
    exit 1
  fi

  # Merge the generated kubeconfig into ~/.kube/config and set the context
  mkdir -p ~/.kube
  if [[ -f ~/.kube/config ]]; then
    echo "Merging kubeconfig into ~/.kube/config..."
    cp ~/.kube/config ~/.kube/config.bak
    KUBECONFIG="$KUBECONFIG_PATH:$HOME/.kube/config" kubectl config view --flatten > ~/.kube/config.merged
    mv ~/.kube/config.merged ~/.kube/config
  else
    cp "$KUBECONFIG_PATH" ~/.kube/config
  fi
  chmod 600 ~/.kube/config

  # Set the new cluster context as default
  local ctx
  ctx=$(kubectl --kubeconfig="$KUBECONFIG_PATH" config current-context)
  kubectl config use-context "$ctx"

  export KUBECONFIG="$HOME/.kube/config"

  # Merge the generated talosconfig into ~/.talos/config and set the context.
  # Mirrors the kubeconfig block so talosctl works from any cwd — without
  # this, talosctl falls back to an empty ~/.talos/config and errors with
  # "failed to determine endpoints".
  mkdir -p ~/.talos
  if [[ -f ~/.talos/config && -s ~/.talos/config ]]; then
    echo "Merging talosconfig into ~/.talos/config..."
    cp ~/.talos/config ~/.talos/config.bak
    talosctl --talosconfig ~/.talos/config config merge "$TALOSCONFIG_PATH"
  else
    cp "$TALOSCONFIG_PATH" ~/.talos/config
  fi
  chmod 600 ~/.talos/config

  local talos_ctx
  talos_ctx=$(talosctl --talosconfig "$TALOSCONFIG_PATH" config info --output json | jq -r '.context')
  talosctl config context "$talos_ctx"

  echo
  echo "Cluster nodes:"
  kubectl get nodes
}

# ----------------------------------------------------------------------------
# Step 2: bootstrap Flux against this repo
# ----------------------------------------------------------------------------

step2_flux_bootstrap() {
  step_header "Step 2/5: flux bootstrap"

  flux bootstrap git \
    --url="$GIT_URL" \
    --branch="$FLUX_BRANCH" \
    --path="$FLUX_PATH" \
    --token-auth \
    --password="$GIT_TOKEN"

  echo
  wait_for_flux_kustomization flux-system flux-system 300s
}

# ----------------------------------------------------------------------------
# Step 3: activate Vault from the developer machine
# ----------------------------------------------------------------------------
# The Flux vault Kustomization deploys Vault as a 3-replica HA Raft cluster.
# Vault starts up sealed and uninitialized — it needs an `operator init` and
# 3-of-5 unseal keys before it can serve requests. This step is run from the
# developer machine via kubectl exec because the in-cluster vault-init Job
# approach is broken (the hashicorp/vault image lacks kubectl).
#
# Flow:
#   1. wait for the vault StatefulSet and every replica to be Running
#      (wait_for_vault_pods auto-detects replica count)
#   2. wait for vault-0's vault binary to respond to `vault status`
#      (vault_wait_pod_responsive)
#   3. branch on initialization state:
#      - already initialized: read keys + token from vault-init-keys Secret
#        (re-run safe)
#      - not yet initialized: vault_operator_init, persist to local backup +
#        K8s Secret
#   4. unseal every Vault replica via vault_unseal_all_pods
#   5. enable KV v2 at secret/ via vault_enable_kv_v2
#   6. create vault-token (external-secrets ns) and vault-tofu-credentials
#      (flux-system ns) so ESO and tofu-controller can authenticate to Vault

step3_activate_vault() {
  step_header "Step 3/5: activate Vault (init + unseal + operator credentials)"

  wait_for_vault_pods "$VAULT_NAMESPACE"
  vault_wait_pod_responsive "$VAULT_NAMESPACE" vault-0

  local unseal_key_1 unseal_key_2 unseal_key_3 unseal_key_4 unseal_key_5 root_token

  if vault_pod_initialized "$VAULT_NAMESPACE" vault-0; then
    echo "Vault is already initialized."
    if ! kubectl -n "$VAULT_NAMESPACE" get secret "$VAULT_INIT_KEYS_SECRET" >/dev/null 2>&1; then
      echo "ERROR: Vault is initialized but $VAULT_INIT_KEYS_SECRET secret does not exist." >&2
      echo "       Cannot recover unseal keys. Restore them from your backup." >&2
      exit 1
    fi
    echo "Loading existing keys from $VAULT_NAMESPACE/$VAULT_INIT_KEYS_SECRET..."
    unseal_key_1=$(kubectl -n "$VAULT_NAMESPACE" get secret "$VAULT_INIT_KEYS_SECRET" -o jsonpath='{.data.unseal-key-1}' | base64 -d)
    unseal_key_2=$(kubectl -n "$VAULT_NAMESPACE" get secret "$VAULT_INIT_KEYS_SECRET" -o jsonpath='{.data.unseal-key-2}' | base64 -d)
    unseal_key_3=$(kubectl -n "$VAULT_NAMESPACE" get secret "$VAULT_INIT_KEYS_SECRET" -o jsonpath='{.data.unseal-key-3}' | base64 -d)
    unseal_key_4=$(kubectl -n "$VAULT_NAMESPACE" get secret "$VAULT_INIT_KEYS_SECRET" -o jsonpath='{.data.unseal-key-4}' | base64 -d)
    unseal_key_5=$(kubectl -n "$VAULT_NAMESPACE" get secret "$VAULT_INIT_KEYS_SECRET" -o jsonpath='{.data.unseal-key-5}' | base64 -d)
    root_token=$(kubectl -n "$VAULT_NAMESPACE" get secret "$VAULT_INIT_KEYS_SECRET" -o jsonpath='{.data.root-token}' | base64 -d)
  else
    echo "Initializing Vault (5 keys, threshold 3)..."
    local init_output
    init_output=$(vault_operator_init "$VAULT_NAMESPACE" 5 3)

    unseal_key_1=$(echo "$init_output" | jq -r '.unseal_keys_b64[0]')
    unseal_key_2=$(echo "$init_output" | jq -r '.unseal_keys_b64[1]')
    unseal_key_3=$(echo "$init_output" | jq -r '.unseal_keys_b64[2]')
    unseal_key_4=$(echo "$init_output" | jq -r '.unseal_keys_b64[3]')
    unseal_key_5=$(echo "$init_output" | jq -r '.unseal_keys_b64[4]')
    root_token=$(echo "$init_output"  | jq -r '.root_token')

    echo "Saving keys to local backup at $VAULT_INIT_BACKUP_FILE..."
    umask 077
    echo "$init_output" > "$VAULT_INIT_BACKUP_FILE"
    chmod 600 "$VAULT_INIT_BACKUP_FILE"

    echo "Storing keys in $VAULT_NAMESPACE/$VAULT_INIT_KEYS_SECRET (so re-runs are idempotent)..."
    kubectl -n "$VAULT_NAMESPACE" create secret generic "$VAULT_INIT_KEYS_SECRET" \
      --from-literal=unseal-key-1="$unseal_key_1" \
      --from-literal=unseal-key-2="$unseal_key_2" \
      --from-literal=unseal-key-3="$unseal_key_3" \
      --from-literal=unseal-key-4="$unseal_key_4" \
      --from-literal=unseal-key-5="$unseal_key_5" \
      --from-literal=root-token="$root_token" \
      --dry-run=client -o yaml | kubectl apply -f -
  fi

  vault_unseal_all_pods "$VAULT_NAMESPACE" "$unseal_key_1" "$unseal_key_2" "$unseal_key_3"

  echo "Enabling KV v2 secrets engine at secret/..."
  vault_enable_kv_v2 "$VAULT_NAMESPACE" "$root_token" secret

  echo "Creating vault-token Secret in external-secrets namespace (for ClusterSecretStore auth)..."
  kubectl create namespace external-secrets --dry-run=client -o yaml | kubectl apply -f -
  kubectl -n external-secrets create secret generic vault-token \
    --from-literal=token="$root_token" \
    --dry-run=client -o yaml | kubectl apply -f -

  echo "Creating vault-tofu-credentials Secret in flux-system namespace (for in-cluster Terraform CRs)..."
  kubectl -n flux-system create secret generic vault-tofu-credentials \
    --from-literal=vault_token="$root_token" \
    --dry-run=client -o yaml | kubectl apply -f -

  echo
  echo "Vault is initialized, unsealed, KV v2 enabled, and operator credentials written."
  echo "Raft peers:"
  kubectl -n "$VAULT_NAMESPACE" exec vault-0 -- env VAULT_TOKEN="$root_token" \
    vault operator raft list-peers 2>/dev/null || echo "  (single node or list-peers not available)"
}

# ----------------------------------------------------------------------------
# Step 4: apply the Vault tofu module to populate human-managed secrets
# ----------------------------------------------------------------------------

step4_vault_secrets_apply() {
  step_header "Step 4/5: tofu apply Vault secrets"

  echo "Reading root token from $VAULT_NAMESPACE/$VAULT_INIT_KEYS_SECRET..."
  local root_token
  root_token=$(kubectl -n "$VAULT_NAMESPACE" get secret "$VAULT_INIT_KEYS_SECRET" \
    -o jsonpath='{.data.root-token}' | base64 -d)
  if [[ -z "$root_token" ]]; then
    echo "ERROR: empty root token from $VAULT_INIT_KEYS_SECRET" >&2
    exit 1
  fi

  echo "Starting kubectl port-forward to Vault on localhost:8200..."
  kubectl -n "$VAULT_NAMESPACE" port-forward svc/vault 8200:8200 >/dev/null 2>&1 &
  local pf_pid=$!
  trap 'kill $pf_pid 2>/dev/null || true' EXIT
  sleep 3

  (
    cd "$VAULT_TF_DIR"
    export VAULT_TOKEN="$root_token"
    export TF_VAR_vault_addr="http://localhost:8200"
    tofu init -input=false
    tofu apply -auto-approve -input=false
  )

  kill "$pf_pid" 2>/dev/null || true
  trap - EXIT

  echo
  echo "Vault secrets populated."
}

# ----------------------------------------------------------------------------
# Step 5: wait for full Flux reconciliation
# ----------------------------------------------------------------------------

step5_wait_flux_reconciliation() {
  step_header "Step 5/5: wait for full Flux reconciliation"

  echo "Triggering immediate reconcile of the flux-system source..."
  flux reconcile source git flux-system

  echo
  echo "Waiting for every Kustomization in flux-system to reach Ready=True"
  echo "(timeout: 30m — generous because some apps wait on dependencies)..."

  if ! kubectl wait kustomization.kustomize.toolkit.fluxcd.io --all \
       -n flux-system \
       --for=condition=Ready --timeout=1800s; then
    echo "ERROR: not all Kustomizations reached Ready within 30m" >&2
    echo "Current state:" >&2
    flux get kustomizations -A >&2
    exit 1
  fi

  echo
  echo "All Kustomizations Ready. Final state:"
  flux get kustomizations -A
}

# ----------------------------------------------------------------------------
# Main
# ----------------------------------------------------------------------------

main() {
  echo "============================================================"
  echo "Cluster bootstrap: $CLUSTER_NAME"
  echo "============================================================"

  preflight
  step1_hcloud_apply
  step2_flux_bootstrap
  step3_activate_vault
  step4_vault_secrets_apply
  step5_wait_flux_reconciliation

  echo
  echo "============================================================"
  echo "Cluster $CLUSTER_NAME bootstrap complete"
  echo "============================================================"
  echo
  echo "Next steps:"
  echo "  flux get kustomizations -A"
  echo "  kubectl get nodes"
}

main "$@"
