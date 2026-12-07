"""
Aplicación web integrada de RutasVenezuela.

Ejecutar desde app:
    python run_app.py
"""

import hmac
import secrets

from flask import (
    Flask,
    abort,
    flash,
    redirect,
    render_template,
    request,
    session,
    url_for,
)

try:
    import config
except ImportError:
    from app import config

try:
    from manuel.bloque1 import bp as bloque1_bp
    from pablo.bloque2 import bp as bloque2_bp
    from alonso.bloque3 import bp as bloque3_bp
except ImportError:
    from app.manuel.bloque1 import bp as bloque1_bp
    from app.pablo.bloque2 import bp as bloque2_bp
    from app.alonso.bloque3 import bp as bloque3_bp


def crear_app():
    app = Flask(
        __name__,
        template_folder="templates",
    )

    app.config["SECRET_KEY"] = config.SECRET_KEY
    app.config["MAX_CONTENT_LENGTH"] = 2 * 1024 * 1024

    app.register_blueprint(
        bloque1_bp,
        url_prefix="/bloque1",
    )
    app.register_blueprint(
        bloque2_bp,
        url_prefix="/bloque2",
    )
    app.register_blueprint(
        bloque3_bp,
        url_prefix="/bloque3",
    )

    def rol_actual():
        rol = session.get("rol", config.ROL_POR_DEFECTO)
        if rol in config.CUENTAS:
            return rol
        return config.ROL_POR_DEFECTO

    def token_csrf():
        if "csrf" not in session:
            session["csrf"] = secrets.token_hex(16)
        return session["csrf"]

    @app.context_processor
    def contexto_general():
        return {
            "rol": rol_actual(),
            "etiquetas_rol": config.ETIQUETAS_ROL,
            "csrf_token": token_csrf,
        }

    @app.before_request
    def verificar_csrf():
        if request.method == "POST":
            enviado = request.form.get("csrf", "")
            esperado = session.get("csrf", "")

            if not hmac.compare_digest(enviado, esperado):
                abort(
                    400,
                    description=(
                        "Formulario no válido o vencido. "
                        "Recargue la página e intente de nuevo."
                    ),
                )

    @app.get("/")
    def inicio():
        return render_template("inicio.html")

    @app.post("/rol")
    def cambiar_rol():
        nuevo = request.form.get("rol")

        if nuevo in config.CUENTAS:
            session["rol"] = nuevo
            flash(
                f"Ahora actúa como: "
                f"{config.ETIQUETAS_ROL[nuevo]}",
                "ok",
            )

        destino = request.form.get("next", "")
        if not destino.startswith("/") or destino.startswith("//"):
            destino = url_for("inicio")

        return redirect(destino)

    return app


if __name__ == "__main__":
    crear_app().run(
        host="127.0.0.1",
        port=5002,
        debug=False,
    )