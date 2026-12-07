"""
Actor actual y protección CSRF del módulo Bloque 3.
"""

import hmac
import secrets
from functools import wraps

from flask import abort, flash, redirect, request, session, url_for

import config


def rol_actual():
    if "id_cuenta" not in session:
        abort(401, description="Debe iniciar sesión.")

    rol = session.get("rol")
    return rol if rol in config.CUENTAS else None


def requiere_rol(*roles):
    """Permite una ruta solo a los actores indicados."""
    def decorador(vista):
        @wraps(vista)
        def envoltura(*args, **kwargs):
            if rol_actual() not in roles:
                flash(
                    "Su rol actual no tiene acceso a esta operación.",
                    "permiso",
                )
                destino = request.referrer or url_for("bloque3.inicio")
                return redirect(destino)

            return vista(*args, **kwargs)

        return envoltura
    return decorador


def token_csrf():
    if "csrf" not in session:
        session["csrf"] = secrets.token_hex(16)
    return session["csrf"]


def verificar_csrf():
    enviado = request.form.get("csrf", "")
    if not hmac.compare_digest(enviado, session.get("csrf", "")):
        abort(
            400,
            description=(
                "Formulario no válido o vencido. "
                "Recargue la página e intente de nuevo."
            ),
        )