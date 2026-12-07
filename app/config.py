"""
Configuración general de RutasVenezuela.
Todos los valores pueden sobrescribirse mediante variables de entorno.
"""

import os

DSN = os.environ.get("RUTAS_DSN", "localhost:1521/FREEPDB1")
ESQUEMA = os.environ.get("RUTAS_ESQUEMA", "rutas")
CLAVE_APP = os.environ.get("RUTAS_CLAVE_APP", "Rutas_App_2026")

CUENTAS = {
    "visitante": "app_visitante",
    "institucion": "app_institucion",
    "ente": "app_ente",
    "comercio": "app_comercio",
    "guia": "app_guia",
    "administrador": "app_administrador",   # F-08 · CRUD-08 (territorio y categorías)
}

ETIQUETAS_ROL = {
    "visitante": "Visitante",
    "institucion": "Institución",
    "ente": "Ente de turismo",
    "comercio": "Comercio",
    "guia": "Guía",
    "administrador": "Administrador de la plataforma",
}

ROL_POR_DEFECTO = "visitante"
SECRET_KEY = os.environ.get("RUTAS_SECRET_KEY")
if not SECRET_KEY:
    raise RuntimeError("Define RUTAS_SECRET_KEY antes de iniciar la aplicación.")

# Rectángulo APROXIMADO que contiene a Venezuela (incluye la Isla de Aves y la Guayana Esequiba).
# Lo usa el Bloque 1 solo para ADVERTIR en pantalla; RR-01 sigue validando el rango geográfico mundial.
BBOX_VENEZUELA = {"lat_min": 0.5, "lat_max": 15.9, "lon_min": -73.5, "lon_max": -59.5}

TAMANOS_PAGINA = (10, 20, 50)
PAGINA_POR_DEFECTO = 10
TIEMPO_MAX_CONSULTA_MS = 15000
TIEMPO_MAX_ESPERA_POOL_MS = 5000

CUENTA_AUTENTICACION = "app_autenticacion"
CLAVE_AUTENTICACION = os.environ.get(
    "RUTAS_CLAVE_AUTENTICACION",
    CLAVE_APP,
)