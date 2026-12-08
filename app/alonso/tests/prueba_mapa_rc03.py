import os
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

os.environ.setdefault("RUTAS_SECRET_KEY", "clave-de-prueba-solo-local")
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

import run_app


class PruebasMapaRC03(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = run_app.crear_app()
        cls.app.config.update(TESTING=True)

    def cliente_visitante(self):
        cliente = self.app.test_client()
        with cliente.session_transaction() as sesion:
            sesion["id_cuenta"] = 1
            sesion["rol"] = "visitante"
            sesion["usuario"] = "prueba"
        return cliente

    def test_inicio_muestra_mapa_y_acceso_a_rc03(self):
        respuesta = self.cliente_visitante().get("/bloque3/")

        self.assertEqual(respuesta.status_code, 200)
        html = respuesta.get_data(as_text=True)
        self.assertIn("Explorar servicios por ruta", html)
        self.assertIn("MAR CARIBE", html)
        self.assertIn("Valencia", html)
        self.assertIn("Barcelona", html)

    @patch("alonso.bloque3.rutas.q.rutas_rc03", return_value=[])
    @patch("alonso.bloque3.rutas.q.categorias_rc03", return_value=[])
    def test_rc03_con_catalogo_vacio_muestra_ejemplo_y_estado(
        self,
        _categorias,
        _rutas,
    ):
        respuesta = self.cliente_visitante().get("/bloque3/rc-03")

        self.assertEqual(respuesta.status_code, 200)
        html = respuesta.get_data(as_text=True)
        self.assertIn("La consulta aún no tiene opciones cargadas", html)
        self.assertIn("disabled", html)
        self.assertIn("Ejemplo ilustrativo", html)
        self.assertIn("mapa-rc03", html)

    @patch(
        "alonso.bloque3.rutas.q.reporte_rc03",
        return_value=(
            [{"nombre": "Plaza Bolívar", "tipo": "hito",
              "latitud": 10.48, "longitud": -66.9}],
            [{"nombre_servicio": "Café de prueba",
              "categoria_comercial": "Restaurante",
              "nombre_hito": "Plaza Bolívar",
              "nombre_parroquia": "Catedral",
              "nombre_municipio": "Libertador",
              "horario": None,
              "latitud": None,
              "longitud": None,
              "llegada_horas": 0.0}],
            "Plaza Bolívar",
        ),
    )
    @patch(
        "alonso.bloque3.rutas.q.categorias_rc03",
        return_value=["Restaurante"],
    )
    @patch(
        "alonso.bloque3.rutas.q.rutas_rc03",
        return_value=[{
            "nombre_estado": "Distrito Capital",
            "nombre_municipio": "Libertador",
            "nombre_ruta": "Ruta de prueba",
            "duracion_estimada": 1.0,
        }],
    )
    def test_rc03_renderiza_hito_aunque_servicio_no_tenga_coordenadas(
        self,
        _rutas,
        _categorias,
        _reporte,
    ):
        respuesta = self.cliente_visitante().get(
            "/bloque3/rc-03?ruta=0&categoria=Restaurante"
        )

        self.assertEqual(respuesta.status_code, 200)
        html = respuesta.get_data(as_text=True)
        self.assertIn("Plaza Bolívar", html)
        self.assertIn("Café de prueba", html)
        self.assertIn("Datos de la consulta", html)


if __name__ == "__main__":
    unittest.main()
