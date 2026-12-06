"""
RutasVenezuela · Segunda Entrega · Aplicación web (Flask)
Configuración del módulo del Bloque 1 (Manuel Enrique De Ponte).

Todos los valores se pueden cambiar con variables de entorno, sin tocar el código.
"""
import os

# Dónde está Oracle (el contenedor Docker «oracle-rutas» publica el puerto 1521 en esta máquina).
DSN = os.environ.get("RUTAS_DSN", "localhost:1521/FREEPDB1")

# Esquema dueño de las tablas. Las cuentas APP_* entran con CURRENT_SCHEMA apuntando a él.
ESQUEMA = os.environ.get("RUTAS_ESQUEMA", "rutas")

# Clave de demostración de las cuentas APP_* (debe coincidir con CLAVE_DEMO del script 06).
# No se sube a GitHub con otro valor: en el repositorio queda solo el valor de demostración.
CLAVE_APP = os.environ.get("RUTAS_CLAVE_APP", "Rutas_App_2026")

# Cuenta de Oracle que corresponde a cada actor de la aplicación.
CUENTAS = {
    "visitante":   "app_visitante",
    "institucion": "app_institucion",
    "ente":        "app_ente",
    "administrador": "app_administrador",   # F-08 · CRUD-08 (territorio y categorías)
}

# Nombre legible de cada actor (se muestra en la barra superior).
ETIQUETAS_ROL = {
    "visitante":   "Visitante",
    "institucion": "Institución patrimonial",
    "ente":        "Ente de turismo",
    "administrador": "Administrador de la plataforma",
}

ROL_POR_DEFECTO = "visitante"

# Llave de las sesiones del navegador. En producción se define RUTAS_SECRET_KEY.
SECRET_KEY = os.environ.get("RUTAS_SECRET_KEY", "clave-de-desarrollo-rutas-2026")

# Tamaños de página permitidos en las tablas.
TAMANOS_PAGINA = (10, 20, 50)

# Tiempos máximos (milisegundos) para que la aplicación no se quede «pegada».
TIEMPO_MAX_CONSULTA_MS = 15000      # una consulta que tarde más se corta
TIEMPO_MAX_ESPERA_POOL_MS = 5000    # espera máxima por una conexión libre del pool
PAGINA_POR_DEFECTO = 10

# Rectángulo APROXIMADO que contiene a Venezuela (incluye la Isla de Aves y la Guayana Esequiba).
# Se usa solo para ADVERTIR en pantalla (no bloquea ni toca la base de datos): RR-01 sigue
# validando el rango geográfico mundial. Valores a verificar con una fuente oficial (IGVSB).
BBOX_VENEZUELA = {"lat_min": 0.5, "lat_max": 15.9, "lon_min": -73.5, "lon_max": -59.5}
