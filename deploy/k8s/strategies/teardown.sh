#!/usr/bin/env bash
# ./teardown.sh            — namespace deploy-demo
# ./teardown.sh --gateway  — ещё и Envoy Gateway
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

kubectl delete namespace deploy-demo --ignore-not-found --wait=false

if [[ "${1:-}" == "--gateway" ]]; then
  echo "Удаляю Envoy Gateway"
  kubectl delete -f "https://github.com/envoyproxy/gateway/releases/download/${ENVOY_GATEWAY_VERSION:-v1.10.0}/install.yaml" --ignore-not-found || true
  kubectl delete gatewayclass eg --ignore-not-found
fi

echo "teardown отправлен. Манифесты лежат в ${HERE}"
