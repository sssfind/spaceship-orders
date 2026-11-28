#!/usr/bin/env bash
# Удаляет приложения и HTTPRoute. Gateway, Postgres и namespace остаются.
set -euo pipefail
NS="${NS:-deploy-demo}"

echo "Удаляю приложения и маршруты в namespace $NS ..."
kubectl delete httproute --all -n "$NS" --ignore-not-found
kubectl delete deployment order order-v1 order-v2 -n "$NS" --ignore-not-found
kubectl delete service order order-v1 order-v2 -n "$NS" --ignore-not-found
echo "Готово. Gateway order и Postgres на месте."
