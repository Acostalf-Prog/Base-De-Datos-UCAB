"""Pruebas basicas de F-06 sin una conexion real a Oracle."""
import json
import sys
from html.parser import HTMLParser
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RAIZ))

import run_pablo  # noqa: E402
from bloque2 import db, f06_rutas as f06  # noqa: E402

LOG = []
RUTA = dict(nombre_estado="Distrito Capital", nombre_municipio="Libertador",
            nombre_ruta="Casco Histórico")
CLAVE_RUTA = json.dumps(
    ["Distrito Capital", "Libertador", "Casco Histórico"],
    ensure_ascii=False, separators=(",", ":"))
VIA = dict(nombre_estado="Distrito Capital", nombre_municipio="Libertador",
           nombre_via="Avenida Universidad", tipo="avenida",
           condicion_terreno="Asfalto", estado="habilitada")
CLAVE_VIA = json.dumps(
    ["Distrito Capital", "Libertador", "Avenida Universidad"],
    ensure_ascii=False, separators=(",", ":"))


class SelectOptionParser(HTMLParser):
    def __init__(self, nombre):
        super().__init__()
        self.nombre = nombre
        self.seleccionado = False
        self.valores = []

    def handle_starttag(self, tag, attrs):
        atributos = dict(attrs)
        if tag == "select":
            self.seleccionado = atributos.get("name") == self.nombre
        elif tag == "option" and self.seleccionado:
            valor = atributos.get("value")
            if valor:
                self.valores.append(valor)

    def handle_endtag(self, tag):
        if tag == "select":
            self.seleccionado = False


def sim_consultar(rol, sql, binds=None):
    LOG.append((sql, dict(binds or {})))
    if "FROM ruta" in sql and "WHERE nombre_estado=:e" in sql:
        return [dict(RUTA)]
    if "FROM ruta" in sql:
        return [dict(RUTA)]
    if "JOIN parada_de_transporte p" in sql:
        return [dict(codigo_oficial="P-DC-001", nombre_parada="Capitolio",
                     modalidad="metro", tarifa_basica=0,
                     nivel_accesibilidad="Rampas", estado_disponibilidad="activa",
                     nombre_via="Avenida Universidad", estado_via="habilitada",
                     incidencia_activa=0, se_ofrece_transbordo=1)]
    if "JOIN via v" in sql:
        return [dict(VIA, numero_tramos=2, incidencia_activa=0)]
    if "FROM municipio" in sql:
        return [dict(nombre_estado="Distrito Capital", nombre_municipio="Libertador")]
    if "FROM via_modo_recorrido" in sql:
        return [dict(nombre_estado=VIA["nombre_estado"],
                     nombre_municipio=VIA["nombre_municipio"],
                     nombre_via=VIA["nombre_via"], modo_recorrido="a pie")]
    if "NVL(MAX(numero_tramo)" in sql:
        return [dict(siguiente=3)]
    if "FROM tramo_de_via" in sql and "SELECT numero_tramo" in sql:
        return [dict(numero_tramo=1), dict(numero_tramo=2)]
    if "FROM tramo_de_via" in sql:
        return [dict(nombre_estado=VIA["nombre_estado"],
                     nombre_municipio=VIA["nombre_municipio"],
                     nombre_via=VIA["nombre_via"], numero_tramo=1)]
    if "FROM parada_de_transporte" in sql:
        return [dict(codigo_oficial="P-DC-001", nombre_parada="Capitolio",
                     modalidad="metro", nivel_accesibilidad="Rampas",
                     estado_disponibilidad="activa", tarifa_basica=0,
                     frecuencia_paso=8, aforo_maximo=1200, latitud=10.5,
                     longitud=-66.9, elevacion=920,
                     hora_apertura_funcionamiento="05:00",
                     hora_cierre_funcionamiento="23:00")]
    if "FROM conecta" in sql:
        return [dict(codigo_oficial="P-DC-001",
                     nombre_estado=VIA["nombre_estado"],
                     nombre_municipio=VIA["nombre_municipio"],
                     nombre_via=VIA["nombre_via"])]
    if "FROM via" in sql:
        return [dict(VIA)]
    if "FROM se_despliega s" in sql:
        return [dict(ruta_nombre_estado=RUTA["nombre_estado"],
                     ruta_nombre_municipio=RUTA["nombre_municipio"],
                     ruta_nombre_ruta=RUTA["nombre_ruta"],
                     via_nombre_estado=VIA["nombre_estado"],
                     via_nombre_municipio=VIA["nombre_municipio"],
                     via_nombre_via=VIA["nombre_via"])]
    raise AssertionError("SQL no previsto: " + sql[:120])


def sim_una(rol, sql, binds=None):
    filas = sim_consultar(rol, sql, binds)
    return filas[0] if filas else None


def sim_ejecutar(rol, sentencias):
    LOG.extend(sentencias)
    return [1] * len(sentencias)


db.consultar, db.consultar_una, db.ejecutar = sim_consultar, sim_una, sim_ejecutar

app = run_pablo.crear_app()
app.config["TESTING"] = True


def cliente(rol="visitante"):
    cliente = app.test_client()
    with cliente.session_transaction() as sesion:
        sesion["id_cuenta"] = 1
        sesion["rol"] = rol
        sesion["csrf"] = "test-csrf-token"
        token = sesion["csrf"]
    LOG.clear()
    return cliente, token


def main():
    assert app.test_client().get("/transbordos").status_code == 401
    c, _ = cliente()
    respuesta = c.get("/reporte/rc-06?ruta=" + CLAVE_RUTA)
    assert respuesta.status_code == 200
    texto = respuesta.get_data(as_text=True)
    assert "REPORTE RC-06" in texto
    assert "Capitolio" in texto
    assert "Avenida Universidad" in texto
    assert "Transbordo" in texto
    assert c.get("/reporte/rc-06?ruta=no-es-json").status_code == 400

    c, _ = cliente("visitante")
    assert c.get("/transbordos").status_code == 302

    c, token = cliente("institucion")
    respuesta = c.get("/transbordos?ruta=" + CLAVE_RUTA)
    assert respuesta.status_code == 200
    texto = respuesta.get_data(as_text=True)
    assert "Nueva parada" in texto
    assert "Transbordos · RC-06" in texto
    assert "Infraestructura" in texto
    assert "Localización de puntos de transbordo" not in texto
    assert "Reordenar" not in texto and "Mover" not in texto
    assert "Seleccionar / editar" in texto
    parser = SelectOptionParser("territorio")
    parser.feed(texto)
    assert len(parser.valores) == 1
    assert json.loads(parser.valores[0]) == [
        "Distrito Capital", "Libertador"]

    respuesta = c.get("/transbordos?tipo=via&clave=" + CLAVE_VIA)
    assert respuesta.status_code == 200
    texto = respuesta.get_data(as_text=True)
    assert "Guardar cambios de la vía" in texto
    assert "Avenida Universidad" in texto
    respuesta = c.get("/transbordos?tipo=parada&codigo=P-DC-001")
    assert respuesta.status_code == 200
    assert "Guardar cambios de la parada" in respuesta.get_data(as_text=True)

    respuesta = c.get("/reporte/rc-06?ruta=" + CLAVE_RUTA)
    assert respuesta.status_code == 200
    texto = respuesta.get_data(as_text=True)
    assert "Localización de puntos de transbordo" in texto
    assert "Crear vía" not in texto

    c, token = cliente("institucion")
    respuesta = c.post("/transbordos/accion/via-crear", data={
        "csrf": token, "territorio": parser.valores[0],
        "nombre_via": "Nueva avenida", "tipo": "avenida",
        "condicion_terreno": "Asfalto", "estado_via": "habilitada",
        "modos": ["a pie"], "asociar_ruta": CLAVE_RUTA,
    })
    assert respuesta.status_code == 302
    assert any("pkg_b2_infraestructura.crear_via" in sql for sql, _ in LOG)
    assert any("INSERT INTO se_despliega" in sql for sql, _ in LOG)

    c, token = cliente("institucion")
    respuesta = c.post("/transbordos/accion/tramo-editar", data={
        "csrf": token, "estado": VIA["nombre_estado"],
        "municipio": VIA["nombre_municipio"], "nombre_via": VIA["nombre_via"],
        "numero_actual": "2", "nuevo_numero": "1",
    })
    assert respuesta.status_code == 404
    assert not any("UPDATE tramo_de_via SET numero_tramo=CASE" in sql
                   for sql, _ in LOG if isinstance(sql, str))

    c, token = cliente("institucion")
    respuesta = c.post("/transbordos/accion/tramo-crear", data={
        "csrf": token, "via_clave": CLAVE_VIA,
    })
    assert respuesta.status_code == 302
    assert any("pkg_b2_infraestructura.crear_tramo" in sql for sql, _ in LOG)

    c, token = cliente("institucion")
    respuesta = c.post("/transbordos/accion/parada-editar", data={
        "csrf": token, "codigo_oficial": "P-DC-001",
        "nombre_parada": "Capitolio", "modalidad": "metro",
        "nivel_accesibilidad": "Rampas", "estado_disponibilidad": "activa",
        "tarifa_basica": "0", "frecuencia_paso": "8", "aforo_maximo": "1200",
        "latitud": "10.5", "longitud": "-66.9", "elevacion": "920",
        "hora_apertura": "05:00", "hora_cierre": "23:00",
        "vias": [CLAVE_VIA],
    })
    assert respuesta.status_code == 302
    assert any("DELETE FROM conecta" in sql for sql, _ in LOG if isinstance(sql, str))

    def sim_editar_parada_sin_cambios(rol, sentencias):
        LOG.extend(sentencias)
        return [
            0 if sql.startswith("DELETE FROM conecta") else 1
            for sql, _ in sentencias
        ]

    ejecutar_original = db.ejecutar
    db.ejecutar = sim_editar_parada_sin_cambios
    try:
        c, token = cliente("institucion")
        respuesta = c.post("/transbordos/accion/parada-editar", data={
            "csrf": token, "codigo_oficial": "P-DC-001",
            "nombre_parada": "Capitolio", "modalidad": "metro",
            "nivel_accesibilidad": "Rampas", "estado_disponibilidad": "activa",
            "tarifa_basica": "0", "frecuencia_paso": "8", "aforo_maximo": "1200",
            "latitud": "10.5", "longitud": "-66.9", "elevacion": "920",
            "hora_apertura": "05:00", "hora_cierre": "23:00",
            "vias": [CLAVE_VIA],
        }, follow_redirects=True)
        assert respuesta.status_code == 200
        assert "Parada «Capitolio» actualizada." in respuesta.get_data(as_text=True)
    finally:
        db.ejecutar = ejecutar_original

    c, token = cliente("institucion")
    respuesta = c.post("/transbordos/accion/parada-crear", data={
        "csrf": token, "codigo_oficial": "P-DC-003",
        "nombre_parada": "Nueva parada", "modalidad": "metro",
        "nivel_accesibilidad": "Acceso a nivel", "estado_disponibilidad": "activa",
        "tarifa_basica": "1.25", "frecuencia_paso": "10", "aforo_maximo": "50",
        "latitud": "10.5", "longitud": "-66.9", "elevacion": "920",
        "hora_apertura": "05:00", "hora_cierre": "23:00",
        "via": CLAVE_VIA,
    })
    assert respuesta.status_code == 302
    assert any("pkg_b2_infraestructura.crear_parada" in sql for sql, _ in LOG)
    print("F-06: pruebas basicas correctas")


if __name__ == "__main__":
    main()
