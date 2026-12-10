#!/usr/bin/env bash
# ==============================================================================
# Script:       audit_backup.sh
# Descripción:  Automatiza la compresión, respaldo en almacenamiento externo,
#               rotación de logs antiguos y notificación por correo para logs
#               de auditoría de servidores de aplicaciones WildFly.
# Compatibilidad: Linux (RHEL/Ubuntu) / Unix (Solaris con GNU tools)
# Creado por Ender Zambrano
# ==============================================================================

set -uo pipefail

# --- Configuración General (Ajustar según entorno) ---
BASE_DIR="/opt/scripts/laboratorio/audit"
WORK_DIR_AUDIT="/var/log/audit"
BACKUP_ROOT="/var/tmp/backup/laboratorio/Audit"
SERVER_IP="192.168.56.101"
LOG_DIR="${BASE_DIR}/logs"
LOG_FILE="${LOG_DIR}/audit_backup.log"
EMAIL_LIST="sysadmin@example.com"

# Parámetros de retención y fechas
CURRENT_YEAR=$(date +%Y)
FECHA=$(date +%Y-%m-%d_%H-%M)
RETENTION_DAYS=1

# --- Funciones Auxiliares ---

log_msg() {
    local message="$1"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ${message}" >> "$LOG_FILE"
}

init_env() {
    mkdir -p "$LOG_DIR"
    # Reiniciar el log de ejecución diaria
    : > "$LOG_FILE"
}

# --- Funciones Principales ---

rotar_server_log() {
    log_msg "=== Iniciando rotación de logs de auditoría antiguos (> ${RETENTION_DAYS} día) ==="
    
    local deleted_count=0
    while IFS= read -r -d '' old_file; do
        log_msg "Eliminando archivo expirado: $(basename "$old_file")"
        rm -f "$old_file"
        ((deleted_count++))
    done < <(find "$WORK_DIR_AUDIT" -maxdepth 1 -type f -ctime +"$RETENTION_DAYS" -name "${CURRENT_YEAR}*.${CURRENT_YEAR}*.*" -print0)

    log_msg "Total de archivos antiguos eliminados: ${deleted_count}"
    log_msg "Listado de archivos vigentes en ${WORK_DIR_AUDIT}:"
    ls -lh "$WORK_DIR_AUDIT" >> "$LOG_FILE" 2>&1
}

enviar_audit_log() {
    log_msg "=== Iniciando respaldo de logs de auditoría (${CURRENT_YEAR}) ==="
    
    local dest_dir="${BACKUP_ROOT}/${SERVER_IP}"
    local processed_count=0

    # Validar que el punto de montaje/directorio de respaldo esté disponible
    if [[ ! -d "$dest_dir" ]]; then
        log_msg "ERROR CRÍTICO: El directorio de respaldo ${dest_dir} no existe o no está montado."
        return 1
    fi

    # Buscar archivos modificados hace más de 24h (-mtime +0)
    while IFS= read -r -d '' file_path; do
        ((processed_count++))
        local file_name
        file_name=$(basename "$file_path")
        local gz_path="${file_path}.gz"

        # Comprimir si aún no tiene extensión .gz
        if [[ "$file_path" != *.gz ]]; then
            if ! gzip -N "$file_path" 2>> "$LOG_FILE"; then
                log_msg "ERROR: Falló la compresión de ${file_name}. Se omite."
                continue
            fi
        else
            gz_path="$file_path"
        fi

        local gz_name
        gz_name=$(basename "$gz_path")

        # Copiar al destino y verificar existencia antes de eliminar el origen
        if cp "$gz_path" "${dest_dir}/${gz_name}"; then
            log_msg "OK: ${gz_name} copiado satisfactoriamente en ${dest_dir}"
            
            if [[ -f "${dest_dir}/${gz_name}" ]]; then
                rm -f "$gz_path"
                log_msg "CLEAN: Archivo origen ${gz_name} eliminado tras verificación."
            fi
        else
            log_msg "ERROR: Falló la transferencia de ${gz_name}. Se conserva archivo en origen."
        fi

    done < <(find "$WORK_DIR_AUDIT" -maxdepth 1 -type f -mtime +0 -name "${CURRENT_YEAR}*.${CURRENT_YEAR}*.*" -print0)

    if [[ $processed_count -eq 0 ]]; then
        log_msg "INFO: No hay archivos pendientes por respaldar en esta ejecución."
    fi

    return 0
}

enviar_correo() {
    if command -v mailx &> /dev/null; then
        mailx -s "${SERVER_IP} [Backup Audit Logs] AUDIT fecha ${FECHA}" $EMAIL_LIST < "$LOG_FILE"
    else
        log_msg "WARN: Comando 'mailx' no disponible. No se envió reporte por correo."
    fi
}

# --- Flujo de Ejecución Principal ---

main() {
    init_env

    log_msg "#################### INICIO RESPALDO AUDIT WILDFLY ####################"
    enviar_audit_log

    log_msg "#################### ROTACIÓN LOGS AUDIT WILDFLY ####################"
    # Descomentar la siguiente línea si se requiere purga local adicional
    # rotar_server_log

    log_msg "#################### FIN DEL PROCESO ####################"
    enviar_correo
}

main "$@"
