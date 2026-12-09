#!/bin/bash
# Genera build/ibgateway.tgz (Jts/ibgateway/<version>) a partir del instalador oficial de IBKR para linux x64.
# El instalador de IBKR solo existe para x64: se ejecuta en un contenedor amd64 (en ARM requiere qemu/binfmt)
# y se elimina el JRE x64 incluido, ya que en el docker ARM se usa el JDK 25 de BellSoft (JAVA_PATH en gatewaystart.sh).
# El tgz resultante se sube como asset de una release de GitHub (ej. v1050) y se referencia en IB_GATEWAY_URL del Dockerfile.
#
# Uso: ./crea_ibgateway_tgz.sh [version_esperada] [canal]
#   ej: ./crea_ibgateway_tgz.sh 10.50.1j stable
set -euo pipefail

EXPECTED="${1:-10.50.1j}"
CHANNEL="${2:-stable}"
MAJOR=$(echo "$EXPECTED" | awk -F. '{print $1 $2}')   # 10.50.1j -> 1050
BASE="https://download2.interactivebrokers.com/installers/ibgateway/${CHANNEL}-standalone"

# IBKR solo publica la version actual de cada canal: comprobar que es la esperada
CURRENT=$(curl -sSL "${BASE}/version.json" | sed -E 's/.*"buildVersion":"([^"]+)".*/\1/')
if [[ "$CURRENT" != "$EXPECTED" ]]; then
    echo "El canal ${CHANNEL} ofrece ${CURRENT}, no ${EXPECTED}. Abortando." >&2
    exit 1
fi

mkdir -p build
docker run --rm --platform linux/amd64 -v "$(pwd)/build:/out" ubuntu:22.04 bash -euo pipefail -c "
    apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl >/dev/null
    curl -sSL -o /tmp/ibgateway.sh '${BASE}/ibgateway-${CHANNEL}-standalone-linux-x64.sh'
    chmod +x /tmp/ibgateway.sh
    /tmp/ibgateway.sh -q -dir /root/Jts/ibgateway/${MAJOR}
    rm -rf /root/Jts/ibgateway/${MAJOR}/jre
    test -f /root/Jts/ibgateway/${MAJOR}/.install4j/i4jparams.conf
    tar -czf /out/ibgateway.tgz -C /root Jts
"
sha256sum build/ibgateway.tgz
echo "Sube build/ibgateway.tgz a la release v${MAJOR} y actualiza IB_GATEWAY_URL y TWS_MAJOR_VRSN si es necesario."
