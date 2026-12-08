"""Actor actual y proteccion CSRF."""
import hmac
import secrets
from functools import wraps

from flask import abort, flash, redirect, request, session, url_for
import config


def rol_sesion():
    """Rol de la sesion autenticada, o None si no hay sesion valida."""
    if "id_cuenta" not in session:
        return None
    rol = session.get("rol")
    return rol if isinstance(rol, str) and rol in config.CUENTAS else None


def rol_actual():
    """Rol de la sesion autenticada; rechaza con 401 si falta sesion o rol valido."""
    if "id_cuenta" not in session:
        abort(401, description="Debe iniciar sesion.")
    rol = session.get("rol")
    if not isinstance(rol, str) or rol not in config.CUENTAS:
        abort(401, description="La sesion no tiene un rol valido.")
    if rol == "administrador":
        abort(403, description="El Bloque 2 no está disponible para este rol.")
    return rol


def requiere_rol(*roles):
    def decorador(vista):
        @wraps(vista)
        def envoltura(*a, **kw):
            if rol_actual() not in roles:
                flash("Su rol actual no tiene acceso a esta operacion.", "permiso")
                return redirect(request.referrer or url_for("bloque2.rutas"))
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
        abort(400, description="Formulario no valido o vencido.")
