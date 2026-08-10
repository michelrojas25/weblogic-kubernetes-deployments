#!/usr/bin/env bash
# Exporta el backend del dominio WebLogic vía NFS nativo del host (nfs-kernel-server).
# En lab mononodo k3s evita el contenedor nfs-server (conflicto rpcbind :111 + nfsd).
set -euo pipefail

NS="${NS:-weblogic-14c}"
EXPORTS_FILE="/etc/exports"

# 1) Detectar ruta del PVC backend (k3s local-path) salvo override
if [[ -n "${NFS_BACKEND_PATH:-}" ]]; then
  BACKEND_PATH="$NFS_BACKEND_PATH"
else
  BACKEND_PATH="$(
    kubectl -n "$NS" get pvc nfs-backend -o jsonpath='{.spec.volumeName}' 2>/dev/null \
      | xargs -I{} find /var/lib/rancher/k3s/storage -maxdepth 1 -type d -name "*{}_weblogic-14c_nfs-backend" 2>/dev/null \
      | head -1
  )"
  if [[ -z "${BACKEND_PATH}" ]]; then
    # Fallback: cualquier PVC nfs-backend de este namespace en storage local-path
    BACKEND_PATH="$(find /var/lib/rancher/k3s/storage -maxdepth 1 -type d -name '*_weblogic-14c_nfs-backend' 2>/dev/null | head -1 || true)"
  fi
fi

NFS_SERVER="${NFS_SERVER:-$(hostname -f 2>/dev/null || hostname)}"

echo "==> Backend NFS: ${BACKEND_PATH:-<vacío>}"
if [[ -z "${BACKEND_PATH}" || ! -d "${BACKEND_PATH}" ]]; then
  cat <<EOF
ERROR: no se encontró el directorio del PVC nfs-backend.

Opciones:
  1) Aplica primero: kubectl apply -f manifests/10-nfs-server.yaml
  2) Define la ruta:
       export NFS_BACKEND_PATH=/var/lib/rancher/k3s/storage/<pvc-xxx>_weblogic-14c_nfs-backend
       $0

EOF
  exit 1
fi

# Asegurar árbol de dominio (WKO escribe aquí tras createIfNotExists)
mkdir -p "${BACKEND_PATH}/domains" "${BACKEND_PATH}/logs"
chown -R 1000:0 "${BACKEND_PATH}" 2>/dev/null || true

EXPORT_LINE="${BACKEND_PATH} *(rw,sync,no_subtree_check,no_root_squash,insecure,fsid=0)"

echo "==> Instalar nfs-kernel-server"
export DEBIAN_FRONTEND=noninteractive
if command -v apt-get >/dev/null; then
  apt-get update -qq
  apt-get install -y -qq nfs-kernel-server
elif command -v dnf >/dev/null; then
  dnf install -y nfs-utils
  systemctl enable --now nfs-server
fi

echo "==> Configurar /etc/exports"
if [[ -f "${EXPORTS_FILE}" ]] && grep -Fq "${BACKEND_PATH}" "${EXPORTS_FILE}" 2>/dev/null; then
  echo "    (export ya presente)"
else
  echo "${EXPORT_LINE}" >> "${EXPORTS_FILE}"
fi

echo "==> Activar export y servicio"
exportfs -ra
systemctl enable nfs-server 2>/dev/null || systemctl enable nfs-kernel-server 2>/dev/null || true
systemctl restart nfs-server 2>/dev/null || systemctl restart nfs-kernel-server 2>/dev/null || true

echo "==> Verificación local"
rpcinfo -p 127.0.0.1 | grep -E '100003|100005' || { echo "ERROR: NFS no registrado en rpcbind"; exit 1; }
mkdir -p /mnt/nfs-test-host
if mountpoint -q /mnt/nfs-test-host; then umount /mnt/nfs-test-host || true; fi
mount -t nfs4 -o nfsvers=4.1,timeo=10,retrans=2,soft 127.0.0.1:/ /mnt/nfs-test-host
ls /mnt/nfs-test-host/domains >/dev/null
umount /mnt/nfs-test-host
echo "OK: NFS host exporta domains/"

echo "==> Escalar a 0 el deployment nfs-server in-cluster (obsoleto en este lab)"
kubectl scale deploy/nfs-server -n "${NS}" --replicas=0 2>/dev/null || true

echo ""
echo "NFS listo. Ajusta manifests/30-domain-pv-pvc.yaml → spec.nfs.server = ${NFS_SERVER}"
echo "Si el PV ya existía con otro server: ./scripts/recreate-domain-pv.sh"
