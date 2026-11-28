#!/usr/bin/env bash
# minikube + Envoy Gateway + Postgres + образ order:strategies.
# Приложение и HTTPRoute каждой стратегии применяются отдельно (см. README.md).
set -euo pipefail

ENVOY_GATEWAY_VERSION="${ENVOY_GATEWAY_VERSION:-v1.10.0}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${HERE}/../../.." && pwd)"

log() { printf '\n\033[1;32m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31mОШИБКА: %s\033[0m\n' "$*" >&2; exit 1; }

for bin in kubectl minikube docker; do
  command -v "$bin" >/dev/null 2>&1 || die "не найден $bin"
done

if minikube status >/dev/null 2>&1; then
  log "minikube уже запущен"
else
  log "Запускаем minikube (docker, 4 CPU / 6 GB)"
  minikube start --driver=docker --cpus=4 --memory=6144 --disk-size=30g
fi
kubectl get nodes

log "Образ order:strategies в docker minikube"
# shellcheck disable=SC2046
eval "$(minikube docker-env)"
docker build -t order:strategies -f "${ROOT}/deploy/docker/order/Dockerfile" "${ROOT}"

log "Envoy Gateway ${ENVOY_GATEWAY_VERSION}"
kubectl apply --server-side -f \
  "https://github.com/envoyproxy/gateway/releases/download/${ENVOY_GATEWAY_VERSION}/install.yaml"
kubectl wait --timeout=5m -n envoy-gateway-system deployment/envoy-gateway \
  --for=condition=Available

log "Namespace, Gateway, Postgres"
kubectl apply -f "${HERE}/00-namespace.yaml"
kubectl apply -f "${HERE}/01-gateway.yaml"
kubectl apply -f "${HERE}/02-postgres.yaml"
kubectl rollout status deploy/orders-db -n deploy-demo --timeout=180s
kubectl wait --timeout=3m -n deploy-demo gateway/order --for=condition=Accepted || true

cat <<'EOF'

База готова. Дальше — одна стратегия за раз (см. README.md):

  ./traffic.sh
  kubectl apply -f strategies/rolling/01-order-v1.yaml

Между стратегиями: ./reset.sh
EOF
