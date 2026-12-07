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
    from acceso import bp as acceso_bp
    from manuel.bloque1 import bp as bloque1_bp
    from pablo.bloque2 import bp as bloque2_bp
    from alonso.bloque3 import bp as bloque3_bp
except ImportError:
    from app.acceso import bp as acceso_bp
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

    app.register_blueprint(acceso_bp)  # inicio y cierre de sesión (/acceso)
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
        # Solo hay actor con sesión autenticada: sin ella, None (no se asume «visitante»).
        if "id_cuenta" not in session:
            return None

        rol = session.get("rol")
        return rol if rol in config.CUENTAS else None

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

            # Sin token en la sesión nunca se acepta (evita que «» == «» deje pasar un POST sin token).
            if not esperado or not hmac.compare_digest(enviado, esperado):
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

    return app


if __name__ == "__main__":
    crear_app().run(
        host="127.0.0.1",
        port=5002,
        debug=False,
    )