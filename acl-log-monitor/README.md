🔐 Linux ACL Log Monitor & Isolated Audit

Script en Shell (POSIX sh) diseñado para automatizar el control de acceso granular mediante Listas de Control de Acceso (setfacl / getfacl) sobre logs rotados en servidores de aplicaciones (WildFly / JBoss / WebLogic), garantizando el principio de mínimo privilegio entre distintos equipos de desarrollo y soporte.

🎯 Problema que resuelve en producción

En servidores compartidos donde múltiples aplicaciones generan trazas en un mismo directorio:
• Otorgar permisos generales a la carpeta compromete la confidencialidad entre áreas.
• Los logs rotados diariamente nacen con los permisos restrictivos del usuario del servicio (ej. wildfly), perdiendo los accesos específicos si no se reasignan automáticamente.
• Escribir logs de monitoreo personalizados en /var/log puede comprometer la partición crítica del sistema operativo.

⚙️ Características técnicas

• Segregación por grupos: Asigna permisos de solo lectura (r--) únicamente a patrones de archivos específicos según el grupo funcional (grp_logs_core, grp_logs_billing).
• Ejecución idempotente: Valida mediante getfacl si la regla ACL ya existe antes de aplicar setfacl, minimizando operaciones de E/S en disco.
• Auditoría aislada: Registra con marca de tiempo (YYYY-MM-DD HH:MM:SS) únicamente las asignaciones nuevas o errores en /var/tmp/log-acl-audit/audit-acl.log, manteniendo intacto /var/log.
• Blindaje operativo: Diseñado para residir en /root/ (chmod 700) y ejecutarse de forma silenciosa vía cron.

🚀 Despliegue y Uso

1. Preparación de directorios padre (ejecución única):bash
# Restringir acceso general (other) y habilitar tránsito (--x) y listado (r-x) controlado
chmod 750 /var/wildfly /var/wildfly/logs /var/wildfly/logs/servers /var/wildfly/logs/servers/server-internal
setfacl -m group:grp_logs_core:--x /var/wildfly /var/wildfly/logs /var/wildfly/logs/servers
setfacl -m group:grp_logs_core:r-x /var/wildfly/logs/servers/server-internal

2. Instalación del script y programación en crontab (root):bash
chmod 700 /root/set-acl-log-linux.sh

Añadir en crontab -e:cron
*/5 * * * * /root/set-acl-log-linux.sh >/dev/null 2>&1

Autor: Ender Zambrano – Administrador de Sistemas IT (Linux / Unix Solaris / Windows)