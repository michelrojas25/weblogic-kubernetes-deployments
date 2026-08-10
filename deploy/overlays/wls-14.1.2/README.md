# Overlay — WebLogic Server 14.1.2

1. **FQDN** — ajusta los patches:
   - `patches/domain-frontend.yaml`
   - `patches/ingress-host.yaml`
   - `patches/middleware-host.yaml`
   - `patches/pv-nfs-server.yaml`
2. **Secrets**:
   ```bash
   cp secrets.yaml.example secrets/secrets.yaml
   # editar contraseñas (no versionar secrets/secrets.yaml)
   ```
3. **Aplicar**:
   ```bash
   kubectl apply -f secrets/secrets.yaml
   kubectl apply -k .
   # Desde la raíz del repositorio:
   # OVERLAY=wls-14.1.2 ./scripts/install.sh
   ```
4. **Ver render**:
   ```bash
   kubectl kustomize .
   ```
