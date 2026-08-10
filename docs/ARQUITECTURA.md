# Arquitectura — WebLogic 14c + NFS + Oracle + Traefik

Alcance de este repositorio (nada de Kafka ni apps de negocio).

```
                    Internet / DNS
                  middleware.host.com   ← FQDN de ejemplo (cámbialo)
                           │
                           │ :7002 HTTPS
                           ▼
                 ┌─────────────────────┐
                 │ Traefik (kube-system)│
                 │ entryPoint weblogic  │
                 └──────────┬──────────┘
                            │ :7001 HTTP
                            ▼
              namespace: weblogic-14c
      ┌─────────────────────────────────────┐
      │ prd-nexia-adminserver                 │
      │ prd-nexia-wls-ms1 / ms2  (wls_cluster) │
      │ PVC domain-shared  ← NFS (host nodo)  │
      │ oracle :1521 (RCU FIN14_*)            │
      └─────────────────────────────────────┘
                            ▲
              namespace: weblogic-operator (WKO)
```

## Namespaces

| Namespace | Rol |
|---|---|
| `kube-system` | Traefik, cert default k3s |
| `weblogic-operator` | Operador WKO |
| `weblogic-14c` | Domain, Oracle, PVC, IngressRoute admin |

## Persistencia

| PVC | Uso |
|---|---|
| `nfs-backend` | Disco que el host exporta por NFS |
| `domain-shared` | Domain home `PRD_nexia` (RWX) |
| `oracle-data` | Datafiles Oracle Free |

## Puertos

| Puerto | Alcance | Destino |
|---|---|---|
| **7002**/TCP HTTPS | Exterior (si abres firewall) | Traefik → AdminServer / console / em |
| **7001**/TCP | Solo cluster | AdminServer (no publicar al host público) |
| **8011**/TCP | Solo cluster | Managed servers |
| **1521**/TCP | Solo cluster | Oracle Free (RCU) — **no** en firewall externo |
| **2049**/TCP | Host / red lab controlada | NFS domain home — **no** a Internet |

Apps de negocio y Kafka = otros repositorios de la serie.
Firewall genérico: [FIREWALL.md](FIREWALL.md).