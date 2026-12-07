"""
Inicio y cierre de sesión de RutasVenezuela (aplicación integrada).
Autoría: Manuel Enrique De Ponte.

Reglas (acordadas con el equipo):
  * El actor sale SOLO de la cuenta verificada en CUENTA_APLICACION; nunca de un formulario.
  * Al entrar se descarta la sesión anterior (evita fijación de sesión) y se escriben las claves
    que esperan los tres bloques: id_cuenta, rol, usuario y los identificadores del actor
    (tipo_documento, numero_documento, rif_institucion, rif_comercio, codigo_licencia, rtn).
  * Mensaje único ante credenciales inválidas (no revela si el usuario existe).
  * Siempre se vuelve al inicio: no se acepta ninguna dirección de retorno externa (sin redirección abierta).
  * La verificación de la clave la hace autentication.autenticar() con el hash de la base.
"""
import secrets
import time

from flask import Blueprint, flash, redirect, render_template, request, session, url_for

try:
    import config
    from autentication import autenticar
except ImportError:
    from app import config
    from app.autentication import autenticar

bp = Blueprint("acceso", __name__, url_prefix="/acceso")

CLAVES_ACTOR = (
    "tipo_documento", "numero_documento", "rif_institucion", "rif_comercio", "codigo_licencia", "rtn",
)
MAX_FALLOS = 5            # intentos fallidos seguidos por sesión antes de pedir una pausa
PAUSA_SEGUNDOS = 30


@bp.route("/entrar", methods=["GET", "POST"])
def entrar():
    if request.method == "POST":
        ahora = time.time()
        if session.get("bloqueado_hasta", 0) > ahora:
            flash("Demasiados intentos fallidos. Espere unos segundos e intente de nuevo.", "error")
            return render_template("acceso_entrar.html"), 429

        usuario = (request.form.get("usuario") or "").strip()
        clave = request.form.get("clave") or ""
        try:
            cuenta = autenticar(usuario, clave)
        except Exception:  # base de datos inalcanzable, etc.
            flash("No fue posible verificar la cuenta en este momento. Intente de nuevo.", "error")
            return render_template("acceso_entrar.html"), 503

        if cuenta is None or cuenta["rol"] not in config.CUENTAS:
            fallos = session.get("fallos", 0) + 1
            session["fallos"] = fallos
            if fallos >= MAX_FALLOS:
                session["bloqueado_hasta"] = ahora + PAUSA_SEGUNDOS
                session["fallos"] = 0
            flash("Usuario o clave incorrectos.", "error")
            return render_template("acceso_entrar.html"), 401

        session.clear()                                   # sesión nueva: sin restos de la anterior
        session["csrf"] = secrets.token_hex(16)           # token propio de la sesión autenticada
        session["id_cuenta"] = cuenta["id_cuenta"]
        session["usuario"] = cuenta["usuario"]
        session["rol"] = cuenta["rol"]
        for k in CLAVES_ACTOR:
            session[k] = cuenta.get(k)
        flash(f"Sesión iniciada como {config.ETIQUETAS_ROL[cuenta['rol']]}.", "ok")
        return redirect(url_for("inicio"))

    return render_template("acceso_entrar.html")


@bp.post("/salir")
def salir():
    session.clear()
    session["csrf"] = secrets.token_hex(16)
    flash("Sesión cerrada.", "ok")
    return redirect(url_for("inicio"))
