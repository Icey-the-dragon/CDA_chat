#!/bin/sh
set -e
SVC="$(kubectl get svc demo -o jsonpath='{.spec.clusterIP}')"
sed "s/__SVC__/$SVC/" /opt/cda/bench.mjs > /tmp/bench-ready.mjs
kubectl wait --for=condition=Ready pod -l app=demo --timeout=120s >/dev/null
POD="$(kubectl get pods -l app=demo --field-selector=status.phase=Running -o jsonpath='{.items[0].metadata.name}')"
kubectl exec "$POD" -- mkdir -p /opt/cda
kubectl cp /tmp/bench-ready.mjs "$POD":/opt/cda/bench.mjs
kubectl exec "$POD" -- node /opt/cda/bench.mjs
