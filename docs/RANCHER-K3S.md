# k3s y Rancher — contexto de instalación

Este laboratorio se validó sobre **k3s** con **Rancher** disponible en el entorno (gestión del cluster y/o del nodo). El repo **no** instala Rancher: asume que ya tienes un cluster Kubernetes usable.

## 1. Variantes de acceso a kubectl

| Escenario | `KUBECONFIG` típico | Notas |
|---|---|---|
| k3s en el mismo nodo | `/etc/rancher/k3s/k3s.yaml` | Root o usuario con permiso de lectura |
| Rancher (kubeconfig exportado) | Ruta del YAML descargado de la UI Rancher | Mismo cluster; namespaces idénticos |
| Variable de entorno | `export KUBECONFIG=…` | Todos los scripts del repo la respetan si la exportas |

```bash
# Ejemplo genérico (elige UNA opción)
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
# export KUBECONFIG=$HOME/.kube/config

kubectl get nodes
kubectl get pods -A | head
```

## 2. Qué aporta Rancher (sin secretos del servidor)

- UI para ver namespaces `weblogic-14c`, `weblogic-operator`, `kube-system`.  
- Descarga de kubeconfig con RBAC acotado (mejor que copiar `k3s.yaml` root a muchos usuarios).  
- Inventario del nodo / cluster; **no sustituye** los manifiestos de este repo.

Los pasos de build de imágenes (`nerdctl` → containerd de k3s) y `install.sh` se ejecutan en un **nodo con k3s** (o con acceso al containerd donde deben vivir las imágenes `weblogic-14c:local`).

## 3. Traefik en k3s

k3s trae Traefik como Ingress. Este lab **añade** un entryPoint `weblogic` en el puerto **7002** mediante:

```bash
kubectl apply -f traefik/traefik-helmchartconfig.yaml
```

(HelmChartConfig de k3s / Rancher. Si usas otro Ingress, deberás adaptar tú la exposición del AdminServer; no está en el alcance de este repo.)

## 4. Requisitos de plataforma (resumen)

- Cluster Ready (k3s ± Rancher).  
- Helm 3 (operator WKO).  
- nerdctl + buildkit contra el containerd del nodo (build de imágenes Oracle).  
- DNS o hosts del FQDN de ejemplo sustituido (`middleware.host.com` → el tuyo).  

Detalle de hardware: [REQUISITOS.md](REQUISITOS.md).  
Certificados: [TLS-TRAEFIK.md](TLS-TRAEFIK.md).  
Puertos en el host: [FIREWALL.md](FIREWALL.md).

## 5. Qué no publicar sobre “tu” Rancher/k3s

En un repo **público**, no incluyas:

- URL real de la UI Rancher  
- Tokens, kubeconfig completos, API keys  
- IPs públicas/privadas del servidor  
- Nombre real del nodo más allá de un FQDN de ejemplo  

Usa placeholders: `https://rancher.example.com`, `TU_FQDN`, `YOUR_NODE_IP`.
