# Arquitectura — WebLogic 14c + NFS + Oracle + Traefik

Documento de arquitectura del lab. El [README](../README.md) solo muestra el diagrama consolidado; **aquí** está el detalle (tablas + todos los diagramas).

Alcance de este repositorio: nada de Kafka, apps de negocio ni Keycloak/SAML.

Fuentes PlantUML + PNG/SVG: [diagrams/](diagrams/). Regenerar: [diagrams/README.md](diagrams/README.md).

---

## Vista general (diagrama consolidado)

![Arquitectura overview](diagrams/01-arquitectura-overview.png)

FQDN de ejemplo: **`middleware.host.com`** (cámbialo en los patches del overlay).

---

## Namespaces y persistencia

![Namespaces y storage](diagrams/03-namespaces-storage.png)

### Namespaces

| Namespace | Rol |
|---|---|
| `kube-system` | Traefik, cert default k3s |
| `weblogic-operator` | Operador WKO |
| `weblogic-14c` | Domain, Oracle, PVC, IngressRoute admin |

### Persistencia

| PVC | Uso |
|---|---|
| `nfs-backend` | Disco que el host exporta por NFS |
| `domain-shared` | Domain home `PRD_nexia` (RWX) |
| `oracle-data` | Datafiles Oracle Free |

### Puertos

| Puerto | Alcance | Destino |
|---|---|---|
| **7002**/TCP HTTPS | Exterior (si abres firewall) | Traefik → AdminServer / console / em |
| **7001**/TCP | Solo cluster | AdminServer (no publicar al host público) |
| **8011**/TCP | Solo cluster | Managed servers |
| **1521**/TCP | Solo cluster | Oracle Free (RCU) — **no** en firewall externo |
| **2049**/TCP | Host / red lab controlada | NFS domain home — **no** a Internet |

Firewall: [FIREWALL.md](FIREWALL.md).

---

## Ciclo de vida: Operator, no Machines

![Lifecycle](diagrams/02-lifecycle-operator.png)

El operator **reemplaza** el modelo clásico *Machine + Node Manager remoto*:

- No hace falta (ni se usa operativamente) un árbol **Machines** para arrancar MS.
- Cada pod trae NM local (`127.0.0.1:5556`); el Admin **no** arranca otros pods por esa vía.
- Arranque / reinicio / escala = Domain/Cluster CR + `kubectl` (borrar pods, `replicas`).
- Remote Console: monitorizar y configurar; no orquestar el lifecycle en k8s.

Detalle: [../README.md](../README.md#por-qué-no-hay-machines-todo-lo-mueve-el-operator) y [OPERACIONES.md](OPERACIONES.md#5-reinicios-escalado-y-por-qué-no-usas-machines).

---

## Flujo de instalación

![Install flow](diagrams/04-flujo-install.png)

Pasos concretos: [../README.md](../README.md#instalación-overlay-por-defecto).

---

## Serie de repositorios (fuera de este alcance)

| Repo (nombre sugerido) | Rol |
|---|---|
| `weblogic-kubernetes-deployments` (este) | Plataforma WLS + Oracle + Traefik + NFS |
| `keycloak-saml` (siguiente) | Keycloak IdP + LDAP + guía SAML 2.0 con WLS como SP |
| apps / WAR | Aplicaciones (incl. app SSO de prueba) |

Apps de negocio y Kafka = otros repositorios de la serie.
