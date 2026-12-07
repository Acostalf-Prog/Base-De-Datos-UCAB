"""
Blueprint del Bloque 3: Actores y Economia Local.
Autoría: Alonso Enrique Acosta Vera.
"""

from flask import Blueprint

bp = Blueprint(
    "bloque3",
    __name__,
    template_folder="templates",
    static_folder="static",
    static_url_path="/static/bloque3",
)

from . import rutas  # noqa: E402,F401