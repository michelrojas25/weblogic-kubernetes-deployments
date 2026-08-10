#!/usr/bin/env bash
# Recrea el PV wls14c-domain-pv cuando cambia nfs.server (campo inmutable).
set -euo pipefail

NS="${NS:-weblogic-14c}"
MANIFEST="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/deploy/base/domain-pv-pvc.yaml}"

echo "==> Detener pods que usan domain-shared"
kubectl delete pod -n "${NS}" -l weblogic.domainUID=prd-nexia --force --grace-period=0 2>/dev/null || true
kubectl delete job -n "${NS}" prd-nexia-introspector --ignore-not-found 2>/dev/null || true
kubectl delete pod -n "${NS}" -l job-name=prd-nexia-introspector --force --grace-period=0 2>/dev/null || true

echo "==> Eliminar PVC/PV actuales"
kubectl delete pvc domain-shared -n "${NS}" --ignore-not-found --wait=true
kubectl delete pv wls14c-domain-pv --ignore-not-found --wait=true

echo "==> Recrear PV/PVC"
kubectl apply -f "${MANIFEST}"
kubectl -n "${NS}" wait --for=jsonpath='{.status.phase}'=Bound pvc/domain-shared --timeout=120s

echo "==> Relanzar dominio"
kubectl patch domain prd-nexia -n "${NS}" --type=merge -p '{"spec":{"restartVersion":"'"$(date +%s)"'"}}'
kubectl get pvc,pv -n "${NS}"
