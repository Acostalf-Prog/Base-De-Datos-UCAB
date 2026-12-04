"""
Módulo del Bloque 1 «Territorio, lugares y realidad aumentada» de la aplicación web RutasVenezuela.
Autoría: Manuel Enrique De Ponte.

Se entrega como un Blueprint de Flask para que Alonso (dueño de la aplicación base) lo registre
con una sola línea:

    from app.manuel.bloque1 import bp as bloque1_bp
    app.register_blueprint(bloque1_bp)

Punto de integración con el inicio de sesión: la función `seguridad.rol_actual()` lee el actor
(visitante / institucion / ente) desde la sesión. Cuando exista el login real, basta con que
éste escriba session["rol"].
"""
from flask import Blueprint

bp = Blueprint(
    "bloque1", __name__,
    template_folder="templates",
    static_folder="static",
    static_url_path="/static/bloque1",
)

from . import rutas  # noqa: E402,F401  (registra las rutas en el Blueprint)
