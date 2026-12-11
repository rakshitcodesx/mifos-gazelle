#!/usr/bin/env bash
# cross-border-mifos.sh -- Deploy the Mifos fork of the GovStack cross-border payment web app

set -euo pipefail

if ! declare -f log_section >/dev/null 2>&1; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  # shellcheck source=../utils/logger.sh
  source "$SCRIPT_DIR/../utils/logger.sh"
fi

CROSS_BORDER_REPO="${CROSS_BORDER_REPO:-$HOME/sandbox-usecase-cross-border-payment}"
MANIFEST_DIR="$CROSS_BORDER_REPO/k8s"

if [[ ! -d "$MANIFEST_DIR" ]]; then
  log_error "Manifest directory not found: $MANIFEST_DIR"
  log_error "Clone the repo or set CROSS_BORDER_REPO to its location."
  exit 1
fi

log_section "Deploying cross-border-mifos"
log_info "Using manifest directory: $MANIFEST_DIR"

log_step "Applying cross-border-mifos manifests"
kubectl apply -f "$MANIFEST_DIR/namespace.yaml"
kubectl apply -f "$MANIFEST_DIR/deployment.yaml"
kubectl apply -f "$MANIFEST_DIR/service.yaml"
kubectl apply -f "$MANIFEST_DIR/ingress.yaml"
log_ok

log_step "Restarting and waiting for deployment rollout"
kubectl rollout restart deployment/cross-border-mifos -n cross-border-mifos
kubectl rollout status deployment/cross-border-mifos -n cross-border-mifos
log_ok

log_banner "Done — https://cross-border.mifos.sandbox.govstack.global"
