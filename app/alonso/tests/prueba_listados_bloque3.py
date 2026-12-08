import os
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

os.environ.setdefault("RUTAS_SECRET_KEY", "clave-de-prueba-solo-local")
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

import run_app
from alonso.bloque3 import consultas, db


class PruebasListadosBloque3(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = run_app.crear_app()
        cls.app.config.update(TESTING=True)

    def cliente(self, rol="visitante", **actor):
        cliente = self.app.test_client()
        with cliente.session_transaction() as sesion:
            sesion["id_cuenta"] = 1
            sesion["rol"] = rol
            sesion["usuario"] = "prueba"
            sesion.update(actor)
        return cliente

    def test_visitante_ve_navegacion_publica_pero_no_credenciales(self):
        respuesta = self.cliente().get("/bloque3/")

        self.assertEqual(respuesta.status_code, 200)
        html = respuesta.get_data(as_text=True)
        self.assertIn("/bloque3/comercios", html)
        self.assertIn("/bloque3/visitantes", html)
        self.assertIn("/bloque3/guias", html)
        self.assertNotIn("/bloque3/credenciales", html)

    def test_listados_requieren_sesion_autenticada(self):
        respuesta = self.app.test_client().get("/bloque3/comercios")
        self.assertEqual(respuesta.status_code, 401)

    @patch(
        "alonso.bloque3.rutas.q.listar_comercios",
        return_value=[{
            "rif_comercio": "J-30112233-4",
            "razon_social": "Café de prueba",
            "categoria_comercial": "Restaurante",
            "permiso_sanitario": "MS-DC-2025-0891",
            "aforo": 45,
        }],
    )
    @patch(
        "alonso.bloque3.rutas.q.listar_instituciones",
        return_value=[{
            "rif_institucion": "G-20001234-1",
            "denominacion_oficial": "Instituto de prueba",
            "decreto_adscripcion": "Decreto de prueba",
            "nivel_territorial_competencia": "Nacional",
            "nombre_funcionario_enlace": "Ana Prueba",
        }],
    )
    @patch(
        "alonso.bloque3.rutas.q.listar_experiencias",
        return_value=[{
            "titulo": "Recorrido de prueba",
            "fecha_activacion": "2026-12-01",
            "fecha_vencimiento": "2026-12-31",
            "porcentaje_descuento": 10,
            "cupo_maximo": 12,
            "codigo_promocional": "PRUEBA10",
            "precio_total": 30,
            "descripcion": "Experiencia de demostración.",
            "rif_comercio": "J-30112233-4",
            "nombre_estado": "Distrito Capital",
            "nombre_municipio": "Libertador",
            "nombre_ruta": "Casco Histórico",
            "codigo_licencia": "G-0231",
            "rtn": "RTN-04512",
        }],
    )
    @patch(
        "alonso.bloque3.rutas.q.listar_visitantes",
        return_value=[{
            "nombres": "Valeria",
            "apellidos": "Pérez",
            "pais_origen": "Venezuela",
            "idioma_nativo": "Español",
        }],
    )
    @patch(
        "alonso.bloque3.rutas.q.listar_guias",
        return_value=[{
            "codigo_licencia": "G-0231",
            "rtn": "RTN-04512",
            "anios_trayectoria": 8,
            "tarifa_horaria": 12,
            "zona_asignada": "Distrito Capital",
            "acreditacion_oficial": "MINTUR-ACRED-2022-0231",
        }],
    )
    def test_listados_principales_muestran_registros(
        self,
        _guias,
        _visitantes,
        _experiencias,
        _instituciones,
        _comercios,
    ):
        cliente = self.cliente(
            tipo_documento="cédula",
            numero_documento="V-28456123",
        )
        casos = (
            ("/bloque3/comercios", "Café de prueba"),
            ("/bloque3/instituciones", "Instituto de prueba"),
            ("/bloque3/experiencias", "Recorrido de prueba"),
            ("/bloque3/visitantes", "Valeria Pérez"),
            ("/bloque3/guias", "G-0231"),
        )

        for ruta, texto in casos:
            with self.subTest(ruta=ruta):
                respuesta = cliente.get(ruta)
                self.assertEqual(respuesta.status_code, 200)
                self.assertIn(texto, respuesta.get_data(as_text=True))

    @patch(
        "alonso.bloque3.rutas.q.listar_credenciales",
        return_value=[{
            "codigo_verificacion": "RV-48K2-9QX",
            "fecha_hora_programada": "2026-12-20 10:00",
            "monto_abonado": 45,
            "cantidad_beneficiarios": 3,
            "estado": "emitido",
        }],
    )
    def test_credenciales_solo_ente_y_sin_identidad_de_visitante(
        self,
        listar_credenciales,
    ):
        respuesta = self.cliente("ente").get("/bloque3/credenciales")

        self.assertEqual(respuesta.status_code, 200)
        html = respuesta.get_data(as_text=True)
        self.assertIn("RV-48K2-9QX", html)
        self.assertNotIn("V-28456123", html)
        listar_credenciales.assert_called_once_with("ente")

        restringida = self.cliente("visitante").get("/bloque3/credenciales")
        self.assertEqual(restringida.status_code, 302)
        listar_credenciales.assert_called_once()

    @patch("alonso.bloque3.consultas.db.consultar", return_value=[])
    def test_visitante_solo_consulta_perfil_asociado_a_su_cuenta(self, consultar):
        filas = consultas.listar_visitantes(
            "visitante",
            tipo_documento="cédula",
            numero_documento="V-28456123",
        )

        self.assertEqual(filas, [])
        sql, binds = consultar.call_args.args[1:3]
        self.assertIn("WHERE tipo_documento = :tipo_documento", sql)
        self.assertIn("AND numero_documento = :numero_documento", sql)
        self.assertEqual(
            binds,
            {
                "tipo_documento": "cédula",
                "numero_documento": "V-28456123",
            },
        )
        self.assertNotIn("grupo_sanguineo", sql)
        self.assertNotIn("telefono_emergencia", sql)

    @patch("alonso.bloque3.consultas.db.consultar")
    def test_visitante_sin_documento_no_consulta_toda_la_tabla(self, consultar):
        self.assertEqual(consultas.listar_visitantes("visitante"), [])
        consultar.assert_not_called()

    @patch("alonso.bloque3.consultas.db.consultar", return_value=[])
    def test_institucion_sin_rif_no_consulta_toda_la_tabla(self, consultar):
        self.assertEqual(consultas.listar_instituciones("institucion"), [])
        consultar.assert_not_called()

    @patch("alonso.bloque3.consultas.db.consultar", return_value=[])
    def test_guia_solo_consulta_su_perfil(self, consultar):
        consultas.listar_guias(
            "guia",
            codigo_licencia="G-0231",
            rtn="RTN-04512",
        )

        sql, binds = consultar.call_args.args[1:3]
        self.assertIn("WHERE codigo_licencia = :codigo_licencia", sql)
        self.assertIn("AND rtn = :rtn", sql)
        self.assertEqual(
            binds,
            {"codigo_licencia": "G-0231", "rtn": "RTN-04512"},
        )

    def test_reporte_rc10_requiere_visitante(self):
        with patch("alonso.bloque3.rutas.q.rutas_rc10", return_value=[]), \
             patch("alonso.bloque3.rutas.q.categorias_rc03", return_value=[]), \
             patch("alonso.bloque3.rutas.q.obtener_visitante", return_value=None):
            respuesta = self.cliente("visitante").get("/bloque3/rc-10")
            self.assertEqual(respuesta.status_code, 200)

    def test_reporte_rc07_visible_para_ente(self):
        with patch("alonso.bloque3.rutas.q.rutas_rc03", return_value=[]):
            respuesta = self.cliente("ente").get("/bloque3/rc-07")
            self.assertEqual(respuesta.status_code, 200)

    def test_editar_visitante_requiere_documento(self):
        respuesta = self.cliente("visitante").get("/bloque3/visitante/editar")
        self.assertEqual(respuesta.status_code, 403)

    @patch("alonso.bloque3.db.ejecutar", return_value=[1, 2, 1, 1])
    def test_actualizar_visitante_reemplaza_preferencias_en_una_transaccion(
        self,
        ejecutar,
    ):
        parametros = {
            "tipo_documento": "cédula",
            "numero_documento": "V-28456123",
            "nombres": "Valeria",
            "apellidos": "Pérez",
            "pais_origen": "Venezuela",
            "idioma_nativo": "Español",
            "grupo_sanguineo": None,
            "telefono_emergencia": None,
        }

        db.actualizar_visitante(
            parametros,
            ["Movilidad reducida", "Rampa de acceso"],
        )

        rol, sentencias = ejecutar.call_args.args
        self.assertEqual(rol, "visitante")
        self.assertEqual(len(sentencias), 4)
        self.assertIn("UPDATE visitante", sentencias[0][0])
        self.assertIn("DELETE FROM visitante_accesibilidad", sentencias[1][0])
        self.assertEqual(sentencias[1][1]["numero_documento"], "V-28456123")
        self.assertEqual(
            [sentencia[1]["accesibilidad"] for sentencia in sentencias[2:]],
            ["Movilidad reducida", "Rampa de acceso"],
        )

    @patch("alonso.bloque3.db.ejecutar", return_value=[1, 2])
    def test_lista_vacia_elimina_todas_las_preferencias(self, ejecutar):
        parametros = {
            "tipo_documento": "cédula",
            "numero_documento": "V-28456123",
        }

        db.actualizar_visitante(parametros, [])

        sentencias = ejecutar.call_args.args[1]
        self.assertEqual(len(sentencias), 2)
        self.assertIn("DELETE FROM visitante_accesibilidad", sentencias[1][0])

    @patch(
        "alonso.bloque3.rutas.q.obtener_visitante",
        return_value={
            "nombres": "Valeria",
            "apellidos": "Pérez",
            "pais_origen": "Venezuela",
            "idioma_nativo": "Español",
        },
    )
    @patch(
        "alonso.bloque3.rutas.q.obtener_accesibilidad",
        return_value=["Movilidad reducida", "Rampa de acceso"],
    )
    def test_editar_visitante_muestra_preferencias_accesibilidad(
        self,
        _obtener_accesibilidad,
        _obtener_visitante,
    ):
        respuesta = self.cliente(
            tipo_documento="cédula",
            numero_documento="V-28456123",
        ).get("/bloque3/visitante/editar")

        self.assertEqual(respuesta.status_code, 200)
        html = respuesta.get_data(as_text=True)
        self.assertIn("Movilidad reducida", html)
        self.assertIn("Rampa de acceso", html)

    @patch("alonso.bloque3.rutas.db.actualizar_visitante")
    @patch(
        "alonso.bloque3.rutas.q.obtener_visitante",
        return_value={
            "nombres": "Valeria",
            "apellidos": "Pérez",
            "pais_origen": "Venezuela",
            "idioma_nativo": "Español",
        },
    )
    @patch("alonso.bloque3.rutas.q.obtener_accesibilidad", return_value=[])
    def test_actualizar_visitante_guarda_accesibilidad_de_su_sesion(
        self,
        _obtener_accesibilidad,
        _obtener_visitante,
        actualizar_visitante,
    ):
        cliente = self.cliente(
            tipo_documento="cédula",
            numero_documento="V-28456123",
        )
        with cliente.session_transaction() as sesion:
            sesion["csrf"] = "token-de-prueba"

        respuesta = cliente.post(
            "/bloque3/visitante/editar",
            data={
                "csrf": "token-de-prueba",
                "tipo_documento": "pasaporte",
                "numero_documento": "P-00000000",
                "nombres": "Valeria",
                "apellidos": "Pérez",
                "pais_origen": "Venezuela",
                "idioma_nativo": "Español",
                "grupo_sanguineo": "",
                "telefono_emergencia": "",
                "accesibilidad": "Movilidad reducida\n\nRampa de acceso\nMovilidad reducida",
            },
        )

        self.assertEqual(respuesta.status_code, 302)
        parametros, accesibilidad = actualizar_visitante.call_args.args
        self.assertEqual(parametros["tipo_documento"], "cédula")
        self.assertEqual(parametros["numero_documento"], "V-28456123")
        self.assertEqual(accesibilidad, ["Movilidad reducida", "Rampa de acceso"])

    @patch("alonso.bloque3.rutas.db.actualizar_visitante")
    def test_preferencia_accesibilidad_mayor_a_80_caracteres_se_rechaza(
        self,
        actualizar_visitante,
    ):
        cliente = self.cliente(
            tipo_documento="cédula",
            numero_documento="V-28456123",
        )
        with cliente.session_transaction() as sesion:
            sesion["csrf"] = "token-de-prueba"

        respuesta = cliente.post(
            "/bloque3/visitante/editar",
            data={
                "csrf": "token-de-prueba",
                "nombres": "Valeria",
                "apellidos": "Pérez",
                "pais_origen": "Venezuela",
                "idioma_nativo": "Español",
                "accesibilidad": "x" * 81,
            },
        )

        self.assertEqual(respuesta.status_code, 400)
        actualizar_visitante.assert_not_called()


if __name__ == "__main__":
    unittest.main()
