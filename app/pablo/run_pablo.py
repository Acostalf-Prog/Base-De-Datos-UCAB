"""Ejecuta el modulo independiente del Bloque 2 (F-02)."""
from flask import Flask

import config
from bloque2 import bp as bloque2_bp


def crear_app():
    app = Flask(__name__)
    app.config["SECRET_KEY"] = config.SECRET_KEY
    app.register_blueprint(bloque2_bp)
    return app


if __name__ == "__main__":
    crear_app().run(host="127.0.0.1", port=5001, debug=False)
