# ─────────────────────────────────────────────────────────────────────────────
# Imagen BASE WebLogic 14c (14.1.2.0.0) Fusion Middleware Infrastructure + JDK 21
# Paquete completo: WLS + Coherence + JRF + EM (FMW Control) + OWSM (sin Forms/Reports/OHS)
# Es la spec.image del recurso Domain. El dominio lo crea el Operator (Domain on PV)
# usando la imagen WDT + RCU de esta imagen.
# Build context: weblogic-14c/docker/
#   artifacts/fmw_14.1.2.0.0_infrastructure.jar
#   artifacts/jdk-21_linux-x64.tar.gz
# ─────────────────────────────────────────────────────────────────────────────
FROM oraclelinux:8-slim

ENV ORACLE_HOME=/u01/app/oracle/Middleware \
    JAVA_HOME=/u01/app/oracle/java/jdk \
    DOMAIN_BASE=/u01/app/oracle/user_projects/domains \
    PATH=/u01/app/oracle/java/jdk/bin:$PATH

RUN microdnf install -y gzip tar libaio hostname net-tools which nc procps-ng \
 && microdnf clean all \
 && useradd -u 1000 -m oracle \
 && mkdir -p /u01/app/oracle \
 && chown -R oracle /u01

USER oracle
WORKDIR /u01/app/oracle

# JDK 21 (certificado para 14.1.2: >= 21.0.4)
COPY --chown=oracle artifacts/jdk-21_linux-x64.tar.gz /tmp/jdk.tar.gz
RUN mkdir -p java/jdk \
 && tar -xzf /tmp/jdk.tar.gz -C java/jdk --strip-components=1 \
 && rm -f /tmp/jdk.tar.gz

# Instalador FMW Infrastructure 14.1.2 (silencioso)
COPY --chown=oracle artifacts/fmw_14.1.2.0.0_infrastructure.jar /tmp/infra.jar
COPY --chown=oracle install.rsp /tmp/install.rsp
COPY --chown=oracle oraInst.loc /tmp/oraInst.loc
RUN $JAVA_HOME/bin/java -jar /tmp/infra.jar -silent \
      -responseFile /tmp/install.rsp -invPtrLoc /tmp/oraInst.loc \
      -ignoreSysPrereqs \
 && rm -f /tmp/infra.jar

# EM/ADF (OHWFilter, SunFontManager) requiere libfreetype en runtime headless.
USER root
RUN microdnf install -y freetype fontconfig \
 && microdnf clean all
USER oracle

# El Operator (introspector) ejecuta WDT createDomain + RCU usando este ORACLE_HOME.
EXPOSE 7001 8011 5556
