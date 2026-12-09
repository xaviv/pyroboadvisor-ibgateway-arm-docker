# Stage 1: build a Java runtime with exactly the modules of the JRE that IBKR bundles (x64 only) with IB Gateway
# IB Gateway 10.50.1j bundles Zulu 25.0.5.0.3 with JavaFX: use the same Java version, BellSoft Liberica *full* JDK for aarch64
# (the plain Liberica JRE lacks jdk.attach, jdk.internal.jvmstat, jdk.internal.le, jdk.internal.ed and jdk.crypto.ec)
# Module list = MODULES in the release file of the jre.tar.gz embedded in ibgateway-stable-standalone-linux-x64.sh
FROM arm64v8/ubuntu:22.04 AS java

ARG JDK_VERSION="bellsoft-jdk25.0.5.0.3+5-linux-aarch64-full.tar.gz"
ARG JDK_URL="https://download.bell-sw.com/java/25.0.5.0.3+5/${JDK_VERSION}"
ARG JAVA_MODULES="java.base,\
java.compiler,\
java.datatransfer,\
java.desktop,\
java.instrument,\
java.logging,\
java.management,\
java.management.rmi,\
java.naming,\
java.net.http,\
java.prefs,\
java.rmi,\
java.scripting,\
java.se,\
java.security.jgss,\
java.security.sasl,\
java.smartcardio,\
java.sql,\
java.sql.rowset,\
java.transaction.xa,\
java.xml,\
java.xml.crypto,\
javafx.base,\
javafx.controls,\
javafx.fxml,\
javafx.graphics,\
javafx.media,\
javafx.swing,\
javafx.web,\
jdk.accessibility,\
jdk.attach,\
jdk.charsets,\
jdk.crypto.cryptoki,\
jdk.crypto.ec,\
jdk.dynalink,\
jdk.httpserver,\
jdk.internal.ed,\
jdk.internal.jvmstat,\
jdk.internal.le,\
jdk.internal.vm.ci,\
jdk.jdwp.agent,\
jdk.jfr,\
jdk.jsobject,\
jdk.localedata,\
jdk.management,\
jdk.management.agent,\
jdk.management.jfr,\
jdk.naming.dns,\
jdk.naming.rmi,\
jdk.net,\
jdk.sctp,\
jdk.security.auth,\
jdk.security.jgss,\
jdk.unsupported,\
jdk.unsupported.desktop,\
jdk.xml.dom,\
jdk.zipfs"

RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y curl ca-certificates binutils && \
    rm -rf /var/lib/apt/lists/*

# binutils: jlink --strip-debug uses objcopy to strip native debug symbols
RUN curl -sSOL "$JDK_URL" && \
    mkdir -p /opt/jdk && \
    tar -xzf "$JDK_VERSION" --strip-components=1 -C /opt/jdk && \
    rm -f "$JDK_VERSION" && \
    /opt/jdk/bin/jlink --module-path /opt/jdk/jmods --add-modules "$JAVA_MODULES" \
        --strip-debug --no-man-pages --no-header-files --output /opt/java && \
    /opt/java/bin/java --list-modules | grep -q javafx.web

# Stage 2: the image
FROM arm64v8/ubuntu:22.04

# Parameters
ENV IbLoginId=
ENV IbPassword=
ENV TradingMode=live
ENV AcceptNonBrokerageAccountWarning=yes
ENV ReadOnlyApi=no
ENV BypassOrderPrecautions=yes
ENV fecha_inicio=2019-01-01
ENV money=100000
ENV numberStocksInPortfolio=10
ENV orderMarginBuy=0.005
ENV orderMarginSell=0.005
ENV apalancamiento=1.7
ENV ring_size=252
ENV rlog_size=22
ENV cabeza=5
ENV seeds=100
ENV percentil=95
ENV prediccion=1
ENV key=
ENV email=
ENV modo=3
ENV hora=10:00
ENV puerto=4001
ENV enable_novnc=1
ENV har=1
ENV hretorno=1
ENV hrandom=1
ENV multiploMantenimiento=6
ENV b=true
ENV eodhd_key=
ENV polygon_key=
ENV email_remitente=
ENV email_destino=
ENV email_app_password=
ENV telegram_apikey=
ENV telegram_channelid=
ENV discord_webhook=

ENV JAVA_HOME=/opt/java
ENV PATH="$JAVA_HOME/bin:$PATH"
ENV DISPLAY=:0
ENV VNC_PORT=5900
ENV NOVNC_PORT=6800
ENV SCREEN_WIDTH=800
ENV SCREEN_HEIGHT=600
ENV SCREEN_DEPTH=16
ENV PYROBOADVISOR_URL="https://github.com/daradija/pyroboadvisor/archive/refs/heads/selfhosting.zip"
ENV PYROBOADVISOR_SHA256="045d5a7444bb5d2e9e3c2995bd8c4ef313d69acd8a234dbaaa085c66b629785d"
ENV IB_GATEWAY_URL="https://github.com/xaviv/pyroboadvisor-ibgateway-arm-docker/releases/download/v1050/ibgateway.tgz"
ENV IBC_VERSION="3.24.2"
ENV IBC_URL="https://github.com/IbcAlpha/IBC/releases/download/${IBC_VERSION}/IBCLinux-${IBC_VERSION}.zip"

ENV PIP_NO_CACHE_DIR=1

# Set up system
RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y wget unzip xvfb libxtst6 libxrender1 libxi6 libxext6 libxss1 libasound2 \
    fluxbox novnc x11vnc websockify libxrandr2 curl libgtk2.0.0 libgtk-3-0 gettext-base pip && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

# Set up Java runtime (built in stage 1)
COPY --from=java /opt/java /opt/java


WORKDIR /opt

# Set up IB Gateway
RUN curl -sSOL "$IB_GATEWAY_URL" && \
    tar -zxf ibgateway.tgz -C /opt && \
    rm ibgateway.tgz

RUN useradd -m -s /bin/bash pyroboadvisor
RUN chown -R pyroboadvisor:pyroboadvisor /opt/Jts

# Set up IBC
RUN curl -sSOL "$IBC_URL" && \
    mkdir -p /opt/ibc && \
    unzip -o "IBCLinux-${IBC_VERSION}.zip" -d /opt && \
    rm "IBCLinux-${IBC_VERSION}.zip"

RUN pip install --no-cache-dir --upgrade pip setuptools wheel && \
    pip install --no-cache-dir typing_extensions pip-tools

# Set up Pyroboadvisor
RUN curl -sSOL "$PYROBOADVISOR_URL" && \
    echo "$PYROBOADVISOR_SHA256 selfhosting.zip" | sha256sum -c - && \
    unzip selfhosting.zip && \
    rm selfhosting.zip && \
    mv pyroboadvisor-selfhosting /home/pyroboadvisor && \
    mkdir /home/pyroboadvisor/pyroboadvisor-selfhosting/private && \
    chown -R pyroboadvisor:pyroboadvisor /home/pyroboadvisor 

# There is an incompatibility between setuptools and multitasking (used by yfinance))
RUN pip install --upgrade "pip<24" "setuptools<70.0.0" "wheel<1.0"

RUN pip install --no-cache-dir multitasking

RUN pip-compile --verbose --no-upgrade /home/pyroboadvisor/pyroboadvisor-selfhosting/requirements.txt --output-file /tmp/compiled.txt && \
    pip install --no-cache-dir -r /home/pyroboadvisor/pyroboadvisor-selfhosting/requirements.txt && \
    pip install --no-cache-dir -r /home/pyroboadvisor/pyroboadvisor-selfhosting/driver/requirements.txt && \
    pip install --no-cache-dir -r /home/pyroboadvisor/pyroboadvisor-selfhosting/vault/requirements.txt

#COPY private/pyroboadvisor.config /home/pyroboadvisor/pyroboadvisor-selfhosting/private/pyroboadvisor.config
RUN chown -R pyroboadvisor:pyroboadvisor /home/pyroboadvisor/pyroboadvisor-selfhosting/private

# Set up launcher
#COPY private/config.ini /opt/config.ini

COPY gatewaystart.sh /opt/gatewaystart.sh
COPY arranca.sh /home/pyroboadvisor/arranca.sh
COPY prepara_con_bitwarden.py /home/pyroboadvisor/pyroboadvisor-selfhosting/prepara_con_bitwarden.py
RUN chown -R pyroboadvisor:pyroboadvisor /home/pyroboadvisor/arranca.sh
RUN chmod a+x *.sh scripts/*.sh

EXPOSE 6800

CMD ["/home/pyroboadvisor/arranca.sh", "start"]
