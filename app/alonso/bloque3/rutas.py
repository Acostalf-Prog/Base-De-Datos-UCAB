"""Rutas web del Bloque 3."""

from flask import render_template

from . import bp
from .seguridad import rol_actual


@bp.get("/")
def inicio():
    return render_template(
        "bloque3/inicio.html",
        rol=rol_actual(),
    )