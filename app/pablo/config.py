"""Configuracion del modulo F-02 de RutasVenezuela."""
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
    "administrador": "app_administrador",
}
ETIQUETAS_ROL = {
    "visitante": "Visitante",
    "institucion": "Institucion",
    "ente": "Experto / ente de turismo",
    "comercio": "Comercio",
    "guia": "Guia",
    "administrador": "Administrador de la plataforma",
}
ROL_POR_DEFECTO = "visitante"
SECRET_KEY = os.environ.get("RUTAS_SECRET_KEY", "clave-de-desarrollo-rutas-2026")
TAMANOS_PAGINA = (10, 20, 50)
PAGINA_POR_DEFECTO = 10
