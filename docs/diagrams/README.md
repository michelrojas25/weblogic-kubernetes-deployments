# Diagramas PlantUML

Fuentes editables (`.puml`) y SVG generados para el README.

| Archivo | Contenido |
|---|---|
| [01-arquitectura-overview.puml](01-arquitectura-overview.puml) | Stack Traefik → WLS → Oracle → NFS + Operator |
| [02-lifecycle-operator.puml](02-lifecycle-operator.puml) | Machines on-prem vs WKO |
| [03-namespaces-storage.puml](03-namespaces-storage.puml) | Namespaces, PVC y puertos |
| [04-flujo-install.puml](04-flujo-install.puml) | Pasos de instalación |

## Regenerar SVG

Requisitos: Java + Graphviz + [PlantUML](https://plantuml.com/).

```bash
# desde la raíz del repo
java -jar /ruta/a/plantuml.jar -tsvg docs/diagrams/*.puml
```

Vista previa online: pega el `.puml` en [PlantUML Web Server](https://www.plantuml.com/plantuml/uml).
