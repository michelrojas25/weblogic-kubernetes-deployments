#!/usr/bin/env bash
# Despliegue WebLogic (infra) vía Kustomize overlay.
# Alcance: Traefik + NFS + Oracle + WKO Domain — sin apps de negocio.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OVERLAY_NAME="${OVERLAY:-wls-14.1.2}"
OVERLAY="${ROOT}/deploy/overlays/${OVERLAY_NAME}"
TRAEFIK="${ROOT}/traefik"
NS="weblogic-14c"
SECRETS_FILE="${SECRETS_FILE:-${OVERLAY}/secrets/secrets.yaml}"

export KUBECONFIG="${KUBECONFIG:-/etc/rancher/k3s/k3s.yaml}"

if [[ ! -d "${OVERLAY}" ]]; then
  echo "ERROR: overlay no existe: ${OVERLAY}"
  echo "Overlays disponibles:"
  ls -1 "${ROOT}/deploy/overlays" 2>/dev/null || true
  exit 1
fi

if [[ ! -f "${SECRETS_FILE}" ]]; then
  echo "ERROR: faltan secretos del dominio."
  echo "  cp ${OVERLAY}/secrets.yaml.example ${OVERLAY}/secrets/secrets.yaml"
  echo "  edita contraseñas (Oracle ↔ rcu_admin_password alineados)"
  echo "  SECRETS_FILE=${SECRETS_FILE}"
  exit 1
fi

command -v kubectl >/dev/null || { echo "kubectl no encontrado"; exit 1; }

echo "==> Overlay: ${OVERLAY_NAME}"
echo "==> 1/8 Traefik (entryPoint weblogic :7002)"
if [[ -f "${TRAEFIK}/traefik-helmchartconfig.yaml" ]]; then
  kubectl apply -f "${TRAEFIK}/traefik-helmchartconfig.yaml"
fi
if [[ -x "${TRAEFIK}/sync-tls-secret.sh" ]]; then
  "${TRAEFIK}/sync-tls-secret.sh" || true
fi

echo "==> 2/8 Secretos del dominio"
kubectl apply -f "${SECRETS_FILE}"

echo "==> 3/8 Namespace + NFS backend (primer apply parcial si hace falta wait)"
# Aplicar todo el overlay; si domain PV falla por NFS aún no exportado, se reintenta
kubectl apply -k "${OVERLAY}" || true

echo "==> 4/8 Export NFS en el host + re-apply PV si hace falta"
kubectl -n "$NS" wait --for=jsonpath='{.status.phase}'=Bound pvc/nfs-backend --timeout=180s 2>/dev/null || true
"${ROOT}/scripts/setup-host-nfs-export.sh"
kubectl apply -k "${OVERLAY}"

echo "==> 5/8 Esperar Oracle"
kubectl -n "$NS" rollout status deploy/oracle --timeout=900s

echo "==> 6/8 PVC domain-shared"
kubectl -n "$NS" wait --for=jsonpath='{.status.phase}'=Bound pvc/domain-shared --timeout=180s

echo "==> 7/8 Esperar pods WLS (Admin + managed) — 1.ª vez DomainAndRCU 15-30 min"
for i in $(seq 1 60); do
  ready="$(kubectl -n "$NS" get pods -l weblogic.domainUID=prd-nexia --no-headers 2>/dev/null | awk '$2=="1/1" && $3=="Running"' | wc -l)"
  total="$(kubectl -n "$NS" get pods -l weblogic.domainUID=prd-nexia --no-headers 2>/dev/null | wc -l)"
  echo "  pods listos: ${ready}/${total}  (intento ${i}/60)"
  [[ "$ready" -ge 3 && "$total" -ge 3 ]] && break
  sleep 30
done

echo "==> 8/8 Estado final"
kubectl -n "$NS" get pods,svc,pvc,domain,cluster,ingressroute

echo ""
echo "Listo. Overlay=${OVERLAY_NAME}"
echo "Consola: https://middleware.host.com:7002/console  (ajusta FQDN del patch del overlay)"
echo "Docs: docs/KUSTOMIZE.md · docs/FIREWALL.md (nftables) · docs/TLS-TRAEFIK.md"
