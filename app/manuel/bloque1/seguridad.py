"""Actor actual de la sesión y protección contra CSRF."""
import hmac
import secrets
from functools import wraps

from flask import abort, flash, redirect, request, session, url_for

import config


def rol_actual():
    rol = session.get("rol", config.ROL_POR_DEFECTO)
    return rol if rol in config.CUENTAS else config.ROL_POR_DEFECTO


def requiere_rol(*roles):
    """Permite la ruta solo a los roles indicados (la base de datos vuelve a verificarlo)."""
    def decorador(vista):
        @wraps(vista)
        def envoltura(*a, **kw):
            if rol_actual() not in roles:
                flash("Su rol actual no tiene acceso a esta operación.", "permiso")
                return redirect(request.referrer or url_for("bloque1.hitos"))
            return vista(*a, **kw)
        return envoltura
    return decorador


def token_csrf():
    if "csrf" not in session:
        session["csrf"] = secrets.token_hex(16)
    return session["csrf"]


def verificar_csrf():
    enviado = request.form.get("csrf", "")
    if not hmac.compare_digest(enviado, session.get("csrf", "")):
        abort(400, description="Formulario no válido o vencido. Recargue la página e intente de nuevo.")
