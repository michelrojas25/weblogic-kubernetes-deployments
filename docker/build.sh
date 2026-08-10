#!/usr/bin/env bash
# Construye las DOS imágenes para WKO Domain on PV (JRF):
#   1) weblogic-14c:local           → runtime WLS 14.1.2 + JDK21 + JRF/RCU
#   2) wls14c-domain-creation:v1    → imagen WDT + modelo de dominio
#
# Requisitos: nerdctl + buildkit apuntando al containerd de k3s.
# Uso: ./docker/build.sh
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
WDT_DIR="${HERE}/wdt-domain"
ART="${HERE}/artifacts"
BASE_IMAGE="${BASE_IMAGE:-weblogic-14c:local}"
WDT_IMAGE="${WDT_IMAGE:-wls14c-domain-creation:v1}"
WDT_VERSION="${WDT_VERSION:-4.3.4}"
CONTAINERD_ADDR="${CONTAINERD_ADDR:-/run/k3s/containerd/containerd.sock}"
NERDCTL="nerdctl --address ${CONTAINERD_ADDR} --namespace k8s.io"

need() {
  command -v "$1" >/dev/null || { echo "ERROR: falta $1"; exit 1; }
}

need nerdctl
need curl
need unzip

mkdir -p "$ART"

# 1) Verificar binarios Oracle en artifacts/
for f in fmw_14.1.2.0.0_infrastructure.jar jdk-21_linux-x64.tar.gz; do
  [[ -f "${ART}/${f}" ]] || {
    echo "ERROR: falta ${ART}/${f}"
    echo "Descarga JDK 21 y fmw_14.1.2.0.0_infrastructure.jar (ver docs/REQUISITOS.md o docker/README.md)"
    exit 1
  }
done

# 2) WebLogic Deploy Tooling (open source) para imagen de creación de dominio
if [[ ! -d "${WDT_DIR}/weblogic-deploy" ]]; then
  echo "==> Descargando WebLogic Deploy Tooling v${WDT_VERSION}"
  curl -fsSL -o /tmp/weblogic-deploy.zip \
    "https://github.com/oracle/weblogic-deploy-tooling/releases/download/release-${WDT_VERSION}/weblogic-deploy.zip"
  unzip -oq /tmp/weblogic-deploy.zip -d "$WDT_DIR"
  rm -f /tmp/weblogic-deploy.zip
fi

# 3) Imagen base WLS + JRF
echo "==> nerdctl build BASE -> ${BASE_IMAGE}"
$NERDCTL build -t "$BASE_IMAGE" -f "${HERE}/Dockerfile" "$HERE"

# 4) Imagen WDT (creación dominio on PV)
echo "==> nerdctl build WDT  -> ${WDT_IMAGE}"
$NERDCTL build -t "$WDT_IMAGE" -f "${WDT_DIR}/Dockerfile" "$WDT_DIR"

echo "==> Imágenes listas:"
$NERDCTL images | grep -E 'weblogic-14c|wls14c-domain-creation' || true
