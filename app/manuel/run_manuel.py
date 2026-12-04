"""
Ejecuta SOLO el módulo del Bloque 1 como una aplicación Flask independiente (para desarrollo
y para validar F-01 sin depender del resto del equipo).

    python run_manuel.py
    -> abrir http://127.0.0.1:5000

Cuando Alonso integre la aplicación base, registra el Blueprint así:
    from bloque1 import bp as bloque1_bp
    app.register_blueprint(bloque1_bp)
"""
from flask import Flask

import config
from bloque1 import bp as bloque1_bp


def crear_app():
    app = Flask(__name__)
    app.config["SECRET_KEY"] = config.SECRET_KEY
    app.register_blueprint(bloque1_bp)
    return app


if __name__ == "__main__":
    # debug=False: el modo de depuración reinicia el servidor y muestra trazas internas.
    crear_app().run(host="127.0.0.1", port=5000, debug=False)
