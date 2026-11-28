# Стратегии деплоя Order (Gateway API + minikube)

Стенд по образцу демо семинара. Отличие: своё приложение `order`, состояние в Postgres
(вне пода), две реплики и больше, readiness/liveness на `/health`, версия в `GET /version`
и в метриках `app_build_info`, `version_requests_total`.

Один и тот же образ `order:strategies`. «Новая версия» — это `APP_VERSION=v2.0.0`:
именно её печатает `/version` и пишет метрика. Так на видео видно, кто ответил,
без второй ветки кода.

Правило: **одна стратегия за раз**. Перед следующей — `./reset.sh`.

## Подготовка

Нужны Docker, minikube, kubectl.

```bash
cd deploy/k8s/strategies
./setup.sh
```

`setup.sh` поднимает minikube (если ещё не запущен), собирает образ внутри docker
minikube, ставит Envoy Gateway v1.10, Gateway `order` и Postgres.

Во втором терминале:

```bash
cd deploy/k8s/strategies
./traffic.sh
```

Ожидаемая строка: `Host: order-v1-xxxxx, Version: v1.0.0`.

## Что снимать

На каждую стратегию — один ролик: слева `./traffic.sh`, справа команды и
`kubectl get pods -n deploy-demo -l app=order -w`. В сдачу положить ролик и
вывод терминала (или `script` / копипаст лога).

Между роликами: `./reset.sh`.

## 1. Rolling

```bash
kubectl apply -f strategies/rolling/01-order-v1.yaml
kubectl rollout status deploy/order -n deploy-demo
# traffic.sh показывает только v1.0.0

kubectl apply -f strategies/rolling/02-order-v2.yaml
kubectl get pods -n deploy-demo -l app=order -w
```

Поды меняются по одному (`maxSurge: 1`, `maxUnavailable: 0`, `minReadySeconds: 10`).
В трафике v1 и v2 чередуются, пока не останется v2.

Откат: `kubectl rollout undo deploy/order -n deploy-demo`.

## 2. Blue/Green

```bash
kubectl apply -f app/order-v1.yaml -f app/order-v2.yaml
kubectl rollout status deploy/order-v1 -n deploy-demo
kubectl rollout status deploy/order-v2 -n deploy-demo

kubectl apply -f strategies/blue-green/httproute-green.yaml   # только v1
kubectl apply -f strategies/blue-green/httproute-blue.yaml    # сразу только v2
kubectl apply -f strategies/blue-green/httproute-green.yaml   # мгновенный откат
```

Обе версии уже Ready. Меняется только HTTPRoute, поды не пересоздаются.

## 3. Canary

```bash
kubectl apply -f app/order-v1.yaml -f app/order-v2.yaml
kubectl rollout status deploy/order-v1 -n deploy-demo
kubectl rollout status deploy/order-v2 -n deploy-demo

kubectl apply -f strategies/canary/httproute-90-10.yaml
kubectl apply -f strategies/canary/httproute-50-50.yaml
kubectl apply -f strategies/canary/httproute-0-100.yaml
```

На каждом шаге подержать трафик 20–30 секунд, чтобы в логе было видно долю.
Откат — снова применить файл с меньшим весом v2.

## 4. A/B

```bash
kubectl apply -f app/order-v1.yaml -f app/order-v2.yaml
kubectl apply -f strategies/ab/httproute-ab.yaml
```

`traffic.sh` без заголовка остаётся на v1. В третьем терминале (порт уже проброшен):

```bash
curl -s -H 'Host: order.local' http://localhost:8888/version
curl -s -H 'Host: order.local' -H 'x-user-group: beta' http://localhost:8888/version
```

Первый ответ — v1, второй — v2.

## 5. Shadow

```bash
kubectl apply -f app/order-v1.yaml -f app/order-v2.yaml
kubectl apply -f strategies/shadow/httproute-shadow.yaml
```

`traffic.sh` печатает только v1: ответ клиенту берётся с v1. Копия каждого
`GET /version` уходит на v2. Это видно в логах v2:

```bash
kubectl logs -n deploy-demo -l version=v2.0.0 --tail=30
```

И в метрике (port-forward на под v2, порт 9090): `version_requests_total{version="v2.0.0"}`.

## Несколько реплик в обычном стенде

`deploy/k8s/order.yaml` тоже выставлен в `replicas: 2`. Заказы лежат в Postgres
`orders-db`, сессии — в Postgres IAM, так что поды взаимозаменяемы. Пробы бьют
в `/health`. `APP_VERSION` попадает в `/health`, `/version` и `app_build_info`.

## Сброс

```bash
./reset.sh          # убрать order и HTTPRoute, оставить Gateway и Postgres
./teardown.sh       # удалить namespace deploy-demo
```
