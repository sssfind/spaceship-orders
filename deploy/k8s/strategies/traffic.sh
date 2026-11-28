#!/usr/bin/env bash
# Непрерывные GET /version через Envoy. Печатает под и APP_VERSION, которые ответили
#   ./traffic.sh         
#   ./traffic.sh 40      # 40 запросов
#   RATE=0.3 ./traffic.sh
set -euo pipefail

NS="${NS:-deploy-demo}"
EG_NS="${EG_NS:-envoy-gateway-system}"
LOCAL_PORT="${LOCAL_PORT:-8888}"
RATE="${RATE:-0.3}"
COUNT="${1:-0}"

SVC="$(kubectl get svc -n "$EG_NS" \
  -l gateway.envoyproxy.io/owning-gateway-name=order,gateway.envoyproxy.io/owning-gateway-namespace=deploy-demo \
  -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)"
if [[ -z "$SVC" ]]; then
  echo "Не найден Envoy-прокси Gateway order в $NS." >&2
  echo "kubectl get gateway -n $NS order" >&2
  exit 1
fi

echo "Пробрасываю :$LOCAL_PORT -> $EG_NS/svc/$SVC:80"
kubectl port-forward -n "$EG_NS" "svc/$SVC" "${LOCAL_PORT}:80" >/tmp/order-traffic-pf.log 2>&1 &
PF_PID=$!
trap 'echo; echo "Останавливаю port-forward (pid $PF_PID)"; kill "$PF_PID" 2>/dev/null || true' EXIT INT TERM

for _ in $(seq 1 40); do
  curl -sf -H 'Host: order.local' "http://localhost:${LOCAL_PORT}/version" >/dev/null 2>&1 && break
  sleep 0.5
done

echo "GET http://localhost:${LOCAL_PORT}/version  Host: order.local  интервал ${RATE}s"
echo "-------------------------------------------------------------------"

i=0
while :; do
  body="$(curl -s -H 'Host: order.local' "http://localhost:${LOCAL_PORT}/version" || echo '<нет ответа>')"
  printf '%s | %s\n' "$(date +%H:%M:%S)" "$body"
  i=$((i + 1))
  if [[ "$COUNT" -gt 0 && "$i" -ge "$COUNT" ]]; then break; fi
  sleep "$RATE"
done
