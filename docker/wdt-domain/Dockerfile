# ─────────────────────────────────────────────────────────────────────────────
# Imagen de creación de dominio (Domain on PV) para el WebLogic Kubernetes Operator.
# Layout requerido por WKO:
#   /auxiliary/weblogic-deploy   -> WebLogic Deploy Tooling (open source)
#   /auxiliary/models            -> modelos WDT (topología + RCUDbInfo JRF)
# Build context: weblogic-14c/docker/wdt-domain/  (ver build.sh)
# ─────────────────────────────────────────────────────────────────────────────
FROM busybox:latest

# El Operator monta esta imagen como initContainer; uid:gid 1000:0 (oracle).
COPY --chown=1000:0 weblogic-deploy /auxiliary/weblogic-deploy
COPY --chown=1000:0 models          /auxiliary/models
