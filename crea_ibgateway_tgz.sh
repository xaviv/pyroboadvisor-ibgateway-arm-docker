#!/bin/bash
# Genera build/ibgateway.tgz (Jts/ibgateway/<version>) a partir del instalador oficial de IBKR para linux x64.
# El instalador de IBKR es un instalador install4j (Java) que incluye un JRE x64. Para poder ejecutarlo tambien
# en ARM (ej. la propia orangepi), se desactiva ese JRE y se usa el JDK de BellSoft de la arquitectura de la maquina,
# con la misma version que exige el instalador (la misma que se usa en el Dockerfile).
# El tgz resultante no incluye JRE: en el docker ARM se usa el runtime creado con jlink (JAVA_PATH en gatewaystart.sh).
# Se sube como asset de una release de GitHub (ej. v1050) y se referencia en IB_GATEWAY_URL del Dockerfile.
#
# Uso: ./crea_ibgateway_tgz.sh [version_esperada] [canal]
#   ej: ./crea_ibgateway_tgz.sh 10.50.1j stable
set -euo pipefail

EXPECTED="${1:-10.50.1j}"
CHANNEL="${2:-stable}"
JDK_RELEASE="25.0.5.0.3+5"   # misma version que el JRE que incluye IBKR y que el Dockerfile
MAJOR=$(echo "$EXPECTED" | awk -F. '{print $1 $2}')   # 10.50.1j -> 1050
BASE="https://download2.interactivebrokers.com/installers/ibgateway/${CHANNEL}-standalone"

case "$(uname -m)" in
    aarch64|arm64) JDK_ARCH=aarch64; DOCKER_PLATFORM=linux/arm64 ;;
    x86_64|amd64)  JDK_ARCH=amd64;   DOCKER_PLATFORM=linux/amd64 ;;
    *) echo "Arquitectura no soportada: $(uname -m)" >&2; exit 1 ;;
esac
JDK_URL="https://download.bell-sw.com/java/${JDK_RELEASE}/bellsoft-jdk${JDK_RELEASE}-linux-${JDK_ARCH}-full.tar.gz"

# IBKR solo publica la version actual de cada canal: comprobar que es la esperada
CURRENT=$(curl -sSL "${BASE}/version.json" | sed -E 's/.*"buildVersion":"([^"]+)".*/\1/')
if [[ "$CURRENT" != "$EXPECTED" ]]; then
    echo "El canal ${CHANNEL} ofrece ${CURRENT}, no ${EXPECTED}. Abortando." >&2
    exit 1
fi

mkdir -p build
# --platform explicito: si hay en cache una imagen ubuntu:22.04 de otra arquitectura, se descarga la correcta
docker run --rm --platform "$DOCKER_PLATFORM" --pull missing -v "$(pwd)/build:/out" ubuntu:22.04 bash -euo pipefail -c "
    apt-get update -qq
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl ca-certificates libxext6 libxrender1 libxtst6 libxi6 >/dev/null
    mkdir -p /tmp/jdk
    curl -sSL '${JDK_URL}' | tar -xz --strip-components=1 -C /tmp/jdk
    curl -sSL -o /tmp/ibgateway.sh '${BASE}/ibgateway-${CHANNEL}-standalone-linux-x64.sh'
    chmod +x /tmp/ibgateway.sh
    INSTALL4J_DISABLE_BUNDLED_JRE=true INSTALL4J_JAVA_HOME_OVERRIDE=/tmp/jdk \
        /tmp/ibgateway.sh -q -dir /root/Jts/ibgateway/${MAJOR}
    rm -rf /root/Jts/ibgateway/${MAJOR}/jre
    test -f /root/Jts/ibgateway/${MAJOR}/.install4j/i4jparams.conf
    test -d /root/Jts/ibgateway/${MAJOR}/jars
    tar -czf /out/ibgateway.tgz -C /root Jts
    chown \$(stat -c '%u:%g' /out) /out/ibgateway.tgz
"
sha256sum build/ibgateway.tgz
echo "Sube build/ibgateway.tgz a la release v${MAJOR} y actualiza IB_GATEWAY_URL y TWS_MAJOR_VRSN si es necesario."
