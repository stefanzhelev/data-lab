#!/usr/bin/env bash
#
# cluster-destroy.sh — tear down the dev cluster completely
#
# Three steps:
#   1. pre-flight checks + confirmation
#   2. tofu destroy hcloud module        (destroy all Hetzner infrastructure)
#   3. clean up local artifacts          (kubeconfig, talosconfig, .terraform)
#
# Kubernetes resources (Flux, Vault, app namespaces) do not need explicit
# cleanup — destroying the Hetzner infrastructure deletes the entire cluster
# and everything running on it.
#
# Required environment variables:
#   AWS_ACCESS_KEY_ID      - Cloudflare R2 access key (state backend for
#   AWS_SECRET_ACCESS_KEY    tofu module)
#
# Options:
#   --force       Skip confirmation prompt
#
# Required CLI tools: tofu
#
# This script is idempotent — re-running after a partial destroy is safe.
# tofu destroy is naturally idempotent and each step gracefully skips if
# the target is already gone.
#
# Shared helpers come from:
#   flux-clusters/common/functions.sh         (require_command, require_vars, ...)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
COMMON_DIR="$REPO_ROOT/flux-clusters/common"

# Source shared helpers
# shellcheck source=../common/functions.sh
source "$COMMON_DIR/functions.sh"

CLUSTER_NAME="dev"
HCLOUD_TF_DIR="$SCRIPT_DIR/terraform/hcloud"
VAULT_TF_DIR="$SCRIPT_DIR/terraform/vault"
KUBECONFIG_PATH="$HCLOUD_TF_DIR/kubeconfig"
TALOSCONFIG_PATH="$HCLOUD_TF_DIR/talosconfig"
VAULT_INIT_BACKUP_FILE="$SCRIPT_DIR/.vault-init.json"

# ----------------------------------------------------------------------------
# Parse arguments
# ----------------------------------------------------------------------------

FORCE=""
while [[ $# -gt 0 ]]; do
  case $1 in
    --force) FORCE="true"; shift ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
done

# ----------------------------------------------------------------------------
# Local helpers
# ----------------------------------------------------------------------------

step_header() {
  echo
  echo "============================================================"
  echo "$1"
  echo "============================================================"
}

# ----------------------------------------------------------------------------
# Step 1: Pre-flight checks
# ----------------------------------------------------------------------------

preflight() {
  step_header "Step 1/3: Pre-flight checks"

  require_command tofu

  require_vars AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY

  echo "Cluster: $CLUSTER_NAME"
  echo

  if [[ "$FORCE" != "true" ]]; then
    echo "This will PERMANENTLY DESTROY the $CLUSTER_NAME cluster,"
    echo "including all Hetzner servers, load balancers, networks,"
    echo "and everything running on the cluster."
    echo
    read -p "Type 'destroy' to confirm: " -r
    if [[ "$REPLY" != "destroy" ]]; then
      echo "Aborted."
      exit 1
    fi
  fi
}

# ----------------------------------------------------------------------------
# Step 2: Destroy Hetzner infrastructure
# ----------------------------------------------------------------------------

step2_hcloud_destroy() {
  step_header "Step 2/3: tofu destroy Hetzner infrastructure"

  (
    cd "$HCLOUD_TF_DIR"
    tofu init -input=false

    # Remove Talos-managed resources from state before destroying.
    # - talos_machine_secrets has lifecycle { prevent_destroy = true }
    # - talos_machine_configuration_apply tries to gracefully reset each node
    #   (leave etcd cluster), which fails once quorum is lost as nodes go down
    # - talos_cluster_kubeconfig / talos_machine_bootstrap are also Talos-only
    # Removing these from state lets tofu skip straight to deleting Hetzner
    # servers, which is all we actually need.
    echo "Removing Talos resources from state (avoids graceful-reset hangs)..."
    for res in $(tofu state list 2>/dev/null | grep '^module\.kubernetes\.talos_' || true); do
      tofu state rm "$res" 2>/dev/null || true
    done

    tofu destroy -auto-approve -input=false
  )

  echo "Hetzner infrastructure destroyed."
}

# ----------------------------------------------------------------------------
# Step 3: Clean up local artifacts
# ----------------------------------------------------------------------------

step3_clean_local() {
  step_header "Step 3/3: Clean up local artifacts"

  # Generated files
  for f in "$KUBECONFIG_PATH" "$TALOSCONFIG_PATH" "$VAULT_INIT_BACKUP_FILE"; do
    if [[ -f "$f" ]]; then
      echo "  Removing $f"
      rm -f "$f"
    fi
  done

  # .terraform directories
  for tfdir in "$HCLOUD_TF_DIR" "$VAULT_TF_DIR"; do
    if [[ -d "$tfdir/.terraform" ]]; then
      echo "  Removing $tfdir/.terraform/"
      rm -rf "$tfdir/.terraform"
    fi
    rm -f "$tfdir/.terraform.lock.hcl" 2>/dev/null || true
  done

  # Remove cluster context from ~/.kube/config
  if [[ -f "$HOME/.kube/config" ]]; then
    local ctx
    ctx=$(kubectl config get-contexts -o name 2>/dev/null | grep -i "$CLUSTER_NAME" || true)
    if [[ -n "$ctx" ]]; then
      echo "  Removing kubectl context: $ctx"
      kubectl config delete-context "$ctx" 2>/dev/null || true
      kubectl config delete-cluster "$ctx" 2>/dev/null || true
      kubectl config delete-user "$ctx" 2>/dev/null || true
    fi
  fi

  # Clean kubeconfig backup from create script
  rm -f "$HOME/.kube/config.bak" 2>/dev/null || true

  echo "Local artifacts cleaned."
}

# ----------------------------------------------------------------------------
# Main
# ----------------------------------------------------------------------------

main() {
  echo "============================================================"
  echo "Cluster destroy: $CLUSTER_NAME"
  echo "============================================================"

  preflight
  step2_hcloud_destroy
  step3_clean_local

  echo
  echo "============================================================"
  echo "Cluster $CLUSTER_NAME has been destroyed"
  echo "============================================================"
  echo
  echo "To recreate, run: ./cluster-create.sh"
}

main "$@"
