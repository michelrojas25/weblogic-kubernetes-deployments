# TLS / certificado SSL — Traefik (Admin WebLogic :7002)

Guía genérica. **No** incluye FQDNs, IPs ni rutas de certificados de un servidor concreto.

## 1. Cómo funciona en este lab

```
Cliente HTTPS  →  Traefik :7002 (termina TLS)  →  AdminServer :7001 (HTTP interno)
```

| Pieza | Default lab | Notas |
|---|---|---|
| EntryPoint | `weblogic` → puerto externo **7002** | `traefik/traefik-helmchartconfig.yaml` |
| Certificado default | Secret Kubernetes `k3s-serving` (namespace `kube-system`) | Auto-generado por k3s; suele ser self-signed |
| IngressRoute | `manifests/70-ingress.yaml` con `tls: {}` | Usa el **default certificate** del tlsStore de Traefik |
| Host de ejemplo | `middleware.host.com` | **Cámbialo** por tu FQDN en el IngressRoute y en DNS |

El navegador puede mostrar “certificado no confiable” con `k3s-serving`. Es esperado en lab cerrado. En un host expuesto a Internet, usa un certificado **válido** para tu FQDN.

## 2. Qué debes cambiar tú

1. **FQDN** en `70-ingress.yaml` (`Host(...)` y `X-Forwarded-Host`).  
2. DNS o `/etc/hosts` del cliente apuntando a la IP del nodo (la IP no se documenta en este repo).  
3. (Opcional) Certificado real en lugar de self-signed.  
4. Firewall del host: abrir **solo** lo necesario (p. ej. 7002/tcp); ver [FIREWALL.md](FIREWALL.md).

## 3. Opción A — Lab con cert de k3s (rápido)

```bash
# Ya lo aplica install.sh
kubectl apply -f traefik/traefik-helmchartconfig.yaml
kubectl apply -f manifests/70-ingress.yaml

# Comprobar (sustituye TU_FQDN)
curl -sk -o /dev/null -w '%{http_code}\n' https://TU_FQDN:7002/console
```

Sin verificar certificado (solo prueba):

```bash
curl -skI https://TU_FQDN:7002/console
```

## 4. Opción B — Certificado propio (recomendado si hay exposición pública)

### 4.1 Materiales (en tu máquina, sin subir la clave privada a Git)

- `fullchain.pem` (certificado + cadena)  
- `privkey.pem` (clave **privada** — no commitear)

Origen típico: ACME/Let's Encrypt, CA corporativa, o cert emitido por tu PKI.  
Este repo **no** incluye pasos específicos de un proveedor de DNS ni cuentas.

### 4.2 Crear Secret TLS en el cluster

```bash
export NS=weblogic-14c
export TLS_SECRET=weblogic-admin-tls   # nombre a tu elección

kubectl -n "$NS" create secret tls "$TLS_SECRET" \
  --cert=/ruta/local/fullchain.pem \
  --key=/ruta/local/privkey.pem \
  --dry-run=client -o yaml | kubectl apply -f -
```

### 4.3 Apuntar la IngressRoute al secret

En `manifests/70-ingress.yaml`, sustituye:

```yaml
  tls: {}
```

por:

```yaml
  tls:
    secretName: weblogic-admin-tls
```

```bash
kubectl apply -f manifests/70-ingress.yaml
```

### 4.4 (Alternativa) Certificado default de Traefik para todos los entryPoints

Actualiza `traefik/traefik-helmchartconfig.yaml`:

```yaml
tlsStore:
  default:
    defaultCertificate:
      secretName: mi-cert-en-kube-system
```

El secret debe existir en el namespace donde corre Traefik (suele ser `kube-system`). Luego `tls: {}` en la IngressRoute usará ese cert.

Helper opcional (copia un secret entre namespaces):

```bash
./traefik/sync-tls-secret.sh
# Variables opcionales: TLS_SRC_SECRET, TLS_DST_SECRET, TLS_NAMESPACES
```

## 5. FrontendHost de WebLogic

En `60-domain-crd.yaml`:

```text
-Dweblogic.FrontendHost=<TU_FQDN>
-Dweblogic.FrontendHTTPSPort=7002
```

Debe coincidir con el host con el que el navegador llama a la consola; si no, redirects de console/EM pueden fallar.

Middleware de la IngressRoute envía `WL-Proxy-SSL: true` y `X-Forwarded-Proto: https` para que WebLogic sepa que el cliente usó HTTPS.

## 6. Renovación

- Cert ACME: renueva fuera del cluster (o con un controlador que uses en **tu** plataforma) y vuelve a `kubectl create secret tls … --dry-run | apply`.  
- Tras renovar, a veces conviene reiniciar Traefik o esperar recarga; no reinicies WebLogic solo por el cert del edge.

## 7. Seguridad (no dejar expuesto de más)

| Riesgo | Mitigación |
|---|---|
| Clave privada en Git | `.gitignore`; secret solo en el cluster |
| Self-signed en Internet | Preferir cert de CA pública/corporativa |
| Console en claro | No publicar :7001 al exterior; solo :7002 vía Traefik |
| SNIs / Host incorrecto | `Host(\`tu-fqdn\`)` estricto en IngressRoute |
| Fuga de hostnames reales en docs | Usar `middleware.host.com` o `TU_FQDN` en el repo público |

## 8. Fallos frecuentes

| Síntoma | Causa probable |
|---|---|
| Cert default de Traefik / nombre no coincide | `Host()` distinto del cert; o aún usas `k3s-serving` |
| Timeouts | Firewall no abre 7002; o entryPoint no aplicado |
| 404 / empty | IngressRoute no aplicada; Traefik sin CRDs |
| Redirect loop console | FrontendHost / proxy SSL headers incorrectos |
