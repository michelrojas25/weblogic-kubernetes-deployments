#!/usr/bin/env bash
# Copia el secreto TLS de kube-system al namespace weblogic-14c (opcional).
# Por defecto este lab usa el store default de Traefik (k3s-serving) y
# IngressRoute con tls: {} — este script solo hace falta si usas secretName propio.
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-/etc/rancher/k3s/k3s.yaml}"
SRC_NS="${TLS_SRC_NS:-kube-system}"
SRC_SECRET="${TLS_SRC_SECRET:-k3s-serving}"
NAMESPACES="${TLS_NAMESPACES:-weblogic-14c}"
DST_SECRET="${TLS_DST_SECRET:-$SRC_SECRET}"

for ns in $NAMESPACES; do
  kubectl get ns "$ns" >/dev/null 2>&1 || kubectl create namespace "$ns"
  kubectl -n "$SRC_NS" get secret "$SRC_SECRET" -o yaml \
    | sed "s/namespace: ${SRC_NS}/namespace: ${ns}/" \
    | sed "s/name: ${SRC_SECRET}/name: ${DST_SECRET}/" \
    | grep -v '^\s*resourceVersion:' \
    | grep -v '^\s*uid:' \
    | grep -v '^\s*creationTimestamp:' \
    | kubectl apply -f -
  echo "OK: secret ${DST_SECRET} en namespace ${ns}"
done
