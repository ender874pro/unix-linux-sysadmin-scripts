#!/bin/sh
# Script monitor creado por Ender Zambrano
# Control de acceso granular por grupos (ACLs) en logs rotados con auditoria aislada

DIR_AUDITORIA="/var/tmp/log-acl-audit"
LOG_AUDITORIA="$DIR_AUDITORIA/audit-acl.log"

# Crea el directorio de auditoria si no existe
if [ ! -d "$DIR_AUDITORIA" ]; then
    mkdir -p "$DIR_AUDITORIA"
    chmod 750 "$DIR_AUDITORIA"
fi

# Funcion para escribir en el log con fecha y hora
registrar_log() {
    FECHA=$(date "+%Y-%m-%d %H:%M:%S")
    echo "[$FECHA] $1" >> "$LOG_AUDITORIA"
}

# Funcion principal: aplica ACL de lectura solo a los archivos especificos y audita cambios
aplicar_acl_grupo() {
    DIR="$1"
    GRUPO="$2"
    PATRONES="$3"

    if [ ! -d "$DIR" ]; then
        registrar_log "AVISO: El directorio $DIR no existe."
        return
    fi

    cd "$DIR" || return

    for PATRON in $PATRONES; do
        for ARCHIVO in $PATRON; do
            [ -e "$ARCHIVO" ] || continue

            if ! /usr/bin/getfacl -p "$ARCHIVO" 2>/dev/null | grep -q "^group:$GRUPO:r--"; then
                if /usr/bin/setfacl -R -m "group:$GRUPO:r--" "$ARCHIVO" 2>/dev/null; then
                    registrar_log "OK: Permiso r-- asignado al grupo '$GRUPO' en $DIR/$ARCHIVO"
                else
                    registrar_log "ERROR: Fallo al asignar permiso al grupo '$GRUPO' en $DIR/$ARCHIVO"
                fi
            fi
        done
    done
}

# --- DEFINICION DE PERMISOS POR GRUPO ---

# Grupo 1: Equipo Core -> Servidor Interno
LOGS_CORE="core-app.log.* service-api.log.* server.log*"
aplicar_acl_grupo "/var/wildfly/logs/servers/server-internal" "grp_logs_core" "$LOGS_CORE"

# Grupo 2: Equipo Facturacion -> Servidor Externo
LOGS_BILLING="billing-rest.log.* transactions-info.log.* server.log*"
aplicar_acl_grupo "/var/wildfly/logs/servers/server-external" "grp_logs_billing" "$LOGS_BILLING"
