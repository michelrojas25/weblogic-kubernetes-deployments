#!/usr/bin/env bash
# Ajuste NodeManager listen address en managed servers (lab).
# NO hardcodea contraseñas. boot.properties debe existir o crearse con env.
set -euo pipefail

NS="${NS:-weblogic-14c}"
DOMAIN_UID="${DOMAIN_UID:-prd-nexia}"

# Si se regenera boot.properties, define la clave del Admin (no la subas a Git):
#   export WLS_BOOT_PASSWORD='...'
# Por defecto solo reescribe ListenAddress; no toca passwords.

for pod in ${DOMAIN_UID}-wls-ms1 ${DOMAIN_UID}-wls-ms2; do
  kubectl -n "$NS" exec "$pod" -c weblogic-server -- bash -c "
    set -e
    srv=\$(hostname | sed \"s/${DOMAIN_UID}-//\")
    export NODEMGR_HOME=/u01/nodemanager/${DOMAIN_UID}/\$srv
    mkdir -p \"\$NODEMGR_HOME\"
    # Escucha en todas las interfaces del pod (requisito típico en K8s)
    if [[ -f \"\$NODEMGR_HOME/nodemanager.properties\" ]]; then
      sed -i 's/^ListenAddress=.*/ListenAddress=0.0.0.0/' \"\$NODEMGR_HOME/nodemanager.properties\" || true
    fi
    boot=/u01/app/oracle/user_projects/domains/*/servers/\$srv/security/boot.properties
    # No escribir password en claro desde este script a menos que WLS_BOOT_PASSWORD esté definido
    if [[ -n \"\${WLS_BOOT_PASSWORD:-}\" ]]; then
      bdir=\$(ls -d /u01/app/oracle/user_projects/domains/*/servers/\$srv/security 2>/dev/null | head -1)
      if [[ -n \"\$bdir\" ]]; then
        printf 'username=%s\npassword=%s\n' \"\${WLS_BOOT_USER:-weblogic}\" \"\$WLS_BOOT_PASSWORD\" > \"\$bdir/boot.properties\"
        echo \"boot.properties actualizado en \$bdir (credenciales desde env)\"
      fi
    fi
    echo \"OK listen/nodemanager en \$srv\"
  "
done
