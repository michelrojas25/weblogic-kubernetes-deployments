#!/usr/bin/env bash
# Instala WebLogic Kubernetes Operator (WKO) vía Helm.
set -euo pipefail

NS="${WKO_NAMESPACE:-weblogic-operator}"
CHART_VERSION="${WKO_CHART_VERSION:-4.3.9}"

helm repo add weblogic-operator https://oracle.github.io/weblogic-kubernetes-operator/charts 2>/dev/null || true
helm repo update

kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f -

helm upgrade --install weblogic-operator weblogic-operator/weblogic-operator \
  --namespace "$NS" \
  --version "$CHART_VERSION" \
  --wait

echo "Operador instalado. Verifica:"
kubectl -n "$NS" get pods
