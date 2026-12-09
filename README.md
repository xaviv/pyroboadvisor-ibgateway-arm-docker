## Objetivo

Contenerizar pyroboadvisor (https://pyroboadvisor.com) y sus dependencias, incluyendo IB gateway, permitiendo alojarlo en un entorno doméstico o privado.

## Requisitos

- Como usuario, espero una interfaz sencilla que permita configurar mi cuenta IBKR y licencia pyroboadvisor, modo vivo (live) y simulación (paper) y otros parámetros de funcionamiento de pyroboadvisor
- Pretendo utilizar ARM64 para poder alojar el contenedor en dispositivos económicos como SBCs ej: raspberry (ARM) o orangepi (Rockchip), o NAS ej: Synology.
 - Como usuario, espero que el docker se reinicie diariamente y se auto-autentique. Espero usar 2FA y controlar la autenticación desde la app de IB instalada en el móvil
- A diferencia de otros dockers con el software de IBKR, la API no se expone fuera del docker y será utilizada internamente

## Instrucciones de uso
- Crea el docker compose file en YAML en el NAS (ver instrucciones en [instrucciones openmediavault](openmediavault.md))
- Arranca manualmente el docker o mediante una tarea programada
- Al arrancar recibirás una solicitud de autorización en el móvil donde hayas configurado el 2FA de IBKR
- En el docker hay novnc (opcional), con lo que puedes conectarte al puerto 6800 usando el navegador para poder interactuar con el sistema y con IBgateway
- También puedes usar docker exec -it pyroboadvisor-pyroboadvisor-1 bash y acceder a los logs en /var/log

## Notas de implementación

- IBgateway 10.50 (desde la 10.48) requiere java 25 y javafx. En ARM no sirve el JRE x64 que incluye el instalador de IBKR, así que se usa la distribución JDK 25 LTS de BellSoft (https://bell-sw.com/pages/downloads/#jdk-25-lts), misma versión (25.0.5.0.3) que el JRE Zulu que incluye IBKR. Es necesario partir del full JDK (incluye javafx, que necesita GTK3): el JRE de BellSoft no incluye todos los módulos que usa IBgateway. En el Dockerfile se usa jlink para crear un runtime con exactamente los módulos del JRE de IBKR (~280 MB en lugar de ~675 MB)
- Se necesita IBC 3.24.2 o superior para IBgateway 10.48 en adelante
- El `ibgateway.tgz` (carpeta `Jts/ibgateway/<versión>` sin JRE) se genera con `make ibgateway-tgz` ([crea_ibgateway_tgz.sh](crea_ibgateway_tgz.sh)) y se publica como release de este repositorio (ej. v1050)
- Utilizo novnc para tener acceso al escritorio x11 desde web
- Utilizo IBC para automatizar el arranque
- Como base de docker uso ubuntu en arm64. Se instala IBgateway y JDK dentro del mismo contenedor
- Utilizo un makefile como base para construir, ejecutar el docker y otras tareas de mantenimiento
- En la carpeta assets hay las plantillas de los archivos de configuración a mover a la carpeta private
- Creada una [rama selfhosting](https://github.com/daradija/pyroboadvisor/tree/selfhosting) en el repositorio de pyroboadvisor para su ejecución desatendida
- Activado reinicio automático del ibgateway en caso de saltar el timeout de autenticación
- Incorporada [integración con bitwarden client](https://github.com/daradija/pyroboadvisor/blob/selfhosting/vault/readme.md)

## Historial de cambios

### Diciembre 2026: IB Gateway 10.50
- **IB Gateway**: actualizado de 10.39 a 10.50 (10.50.1j, canal stable)
- **Java**: IBKR ha pasado IB Gateway de Java 17 a Java 25 (desde la 10.48). Se usa el JDK full de BellSoft 25.0.5.0.3 para aarch64, la misma versión que el JRE Zulu x64 que incluye el instalador de IBKR
- **Runtime reducido con jlink**: el JRE de BellSoft no sirve porque le faltan módulos que incluye el JRE de IBKR (jdk.attach, jdk.internal.jvmstat, entre otros). En su lugar, el Dockerfile crea con jlink un runtime con exactamente los 57 módulos del JRE de IBKR, incluido javafx: ~280 MB en lugar de los ~675 MB del JDK completo
- **IBC**: actualizado de 3.23.0 a 3.24.2, necesario para IB Gateway 10.48 o superior
- **GTK3**: se añade libgtk-3-0, que necesita el javafx de Java 25
- **Nuevo script [crea_ibgateway_tgz.sh](crea_ibgateway_tgz.sh)** (`make ibgateway-tgz`): genera el `ibgateway.tgz` a partir del instalador oficial de IBKR. Comprueba que el canal ofrece la versión esperada y ejecuta el instalador con el JDK de BellSoft de la arquitectura de la máquina en lugar de su JRE x64, por lo que funciona tanto en x86 como en ARM (ej. la propia orangepi) sin emulación. El fichero se publica como release v1050 de este repositorio
- Al actualizar a una nueva versión de IB Gateway, revisar `JAVA_VERSION` y `MODULES` en el fichero `release` del JRE incluido en el instalador de IBKR, y ajustar la versión del JDK y la lista de módulos del Dockerfile

## Referencias útiles

- Docker existente para IBKR: https://github.com/extrange/ibkr-docker
- Componente IBC: https://github.com/IbcAlpha/IBC/blob/3.24.2/resources/userguide.pdf
- IB gateway info: https://www.interactivebrokers.com/lib/cstools/faq/#/content/41571362 (links broken)
- IB gateway download: https://www.interactivebrokers.com/en/trading/ibgateway-stable.php
- Puertos a usar: https://www.interactivebrokers.com/en/?f=%2Fen%2Fgeneral%2Ftws-notes-954.php
		- API (interno, no expuesto): IB gateway live (4001) o IB gateway paper (4002)
		- noVNC (opcional): 6800
- Google groups para TWS: https://groups.io/g/twsapi/topic/install_tws_or_ib_gateway_on/25165590?page=2
- Google groups para IBC: https://groups.io/g/ibcalpha/message/2378?p=%2C%2C%2C20%2C0%2C0%2C0%3A%3Acreated%2C%2Carm%2C20%2C2%2C0%2C110136835
- Cómo crear gmail app passwords: https://support.google.com/mail/answer/185833