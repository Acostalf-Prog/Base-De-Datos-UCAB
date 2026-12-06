"""Modulo F-02 «Filtrado regional y tematico de rutas»."""
from flask import Blueprint

bp = Blueprint(
    "bloque2", __name__,
    template_folder="templates",
    static_folder="static",
    static_url_path="/static/bloque2",
)

from . import f02_rutas  # noqa: E402,F401
from . import f06_rutas  # noqa: E402,F401
from . import f09_rutas  # noqa: E402,F401
