"""Actor actual de la sesión y protección contra CSRF."""
import hmac
import secrets
from functools import wraps

from flask import abort, flash, redirect, request, session, url_for

import config


# Actores con cuenta Oracle y privilegios en el Bloque 1 (script 06 de Manuel). Comercio y guía no los tienen.
ROLES_BLOQUE1 = ("visitante", "institucion", "ente", "administrador")


def rol_sesion():
    """Rol de la sesión autenticada, o None si no hay sesión válida (nunca asume «visitante»)."""
    if "id_cuenta" not in session:
        return None
    rol = session.get("rol")
    return rol if rol in config.CUENTAS else None


def documento_sesion():
    """
    Documento del visitante AUTENTICADO (tipo, número), tal como lo guardó el inicio de sesión.
    Solo existe para el rol «visitante»; para los demás actores devuelve ("", ""). Es la única
    fuente de identidad en las evaluaciones: ningún formulario ni parámetro de la dirección la
    reemplaza, de modo que nadie puede publicar ni consultar a nombre de otra persona.
    """
    if rol_sesion() != "visitante":
        return "", ""
    return (session.get("tipo_documento") or "").strip(), (session.get("numero_documento") or "").strip()


def rol_actual():
    """Rol con el que se conectará a Oracle. Sin sesión autenticada rechaza la solicitud (401).

    El inicio de sesión (app/acceso.py) escribe session["id_cuenta"] y session["rol"] a partir de la
    cuenta verificada en la base de datos; ningún formulario puede elegir el rol.
    """
    rol = rol_sesion()
    if rol is None:
        abort(401, description="Debe iniciar sesión para usar esta sección.")
    if rol not in ROLES_BLOQUE1:
        abort(403, description="Su rol no tiene acceso al módulo de territorio y lugares.")
    return rol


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
