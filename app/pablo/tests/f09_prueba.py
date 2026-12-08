"""Pruebas basicas de F-09 sin una conexion real a Oracle."""
import json
import sys
from datetime import date, datetime
from html.parser import HTMLParser
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RAIZ))

import run_pablo  # noqa: E402
from bloque2 import db  # noqa: E402

LOG = []
RUTA = dict(nombre_estado="Distrito Capital", nombre_municipio="Libertador",
            nombre_ruta="Casco Histórico", fecha_consulta=date.today())
CLAVE_RUTA = json.dumps(
    ["Distrito Capital", "Libertador", "Casco Histórico"],
    ensure_ascii=False, separators=(",", ":"))
ELEMENTOS = [
    dict(id_elemento_afectable=71, tipo_elemento="hito",
         elemento="Plaza Bolívar", estado_elemento="disponible"),
    dict(id_elemento_afectable=72, tipo_elemento="vía",
         elemento="Avenida Universidad", estado_elemento="habilitada"),
]
INCIDENCIA = dict(
    numero_reporte=4001, estado="activa", severidad="media",
    narrativa="Obstrucción parcial", fecha_hora_deteccion=datetime(2026, 1, 2, 9),
    fecha_estimada_efectiva=datetime(2026, 1, 3), id_elemento_afectable=72,
    tipo_elemento="vía", elemento="Avenida Universidad",
    estado_elemento="habilitada", verificador_rif_institucion="G-20001234-1",
    verificador_nombre_funcionario="Carlos Mendoza",
    cerrador_rif_institucion=None, cerrador_nombre_funcionario=None,
    alerta_vencida=1,
)
FUNCIONARIO = dict(rif_institucion="G-20001234-1",
                   nombre_funcionario="Carlos Mendoza")
ESCENARIO = "viable"
ESTADO_INCIDENCIA = "preliminar"
FECHA_INCIDENCIA = datetime(2026, 2, 1)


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


def _obstaculos():
    if ESCENARIO == "no_viable":
        return [
            dict(tipo="hito", elemento="Plaza Bolívar",
                 estado="clausurado temporalmente"),
            dict(tipo="parada", elemento="Capitolio",
                 estado="en mantenimiento"),
            dict(tipo="vía", elemento="Avenida Universidad",
                 estado="habilitada"),
        ]
    if ESCENARIO == "restricciones":
        return [
            dict(tipo="hito", elemento="Plaza Bolívar", estado="disponible"),
            dict(tipo="parada", elemento="Capitolio",
                 estado="fuera de servicio"),
            dict(tipo="vía", elemento="Avenida Universidad",
                 estado="habilitada"),
        ]
    return [
        dict(tipo="hito", elemento="Plaza Bolívar", estado="disponible"),
        dict(tipo="parada", elemento="Capitolio", estado="activa"),
        dict(tipo="vía", elemento="Avenida Universidad", estado="habilitada"),
    ]


def sim_consultar(_rol, sql, binds=None):
    global ESTADO_INCIDENCIA
    assert _rol in {"visitante", "institucion", "ente", "guia"}
    LOG.append((sql, dict(binds or {})))
    if "SELECT nombre_estado, nombre_municipio, nombre_ruta" in sql:
        return [dict(RUTA)]
    if "SELECT tipo, elemento, estado" in sql:
        return _obstaculos()
    if "FROM funcionario_publico" in sql:
        return [dict(FUNCIONARIO)]
    if "FROM visitante" in sql:
        return [dict(id_reportante=501)]
    if "FROM guia_o_baquiano" in sql:
        return [dict(id_reportante=502)]
    if "FROM incidencia i" in sql:
        if "WHERE i.estado IN ('preliminar','activa')" in sql:
            return [dict(INCIDENCIA, estado=ESTADO_INCIDENCIA)] if ESCENARIO == "restricciones" else []
        return [dict(INCIDENCIA, estado=ESTADO_INCIDENCIA)]
    if "elementos_ruta AS (" in sql:
        return [dict(fila) for fila in ELEMENTOS]
    raise AssertionError("SQL no previsto: " + sql[:160])


def sim_una(_rol, sql, binds=None):
    global ESTADO_INCIDENCIA
    assert _rol in {"visitante", "institucion", "ente", "guia"}
    LOG.append((sql, dict(binds or {})))
    if "FROM ruta" in sql:
        return dict(RUTA)
    if "FROM visitante" in sql:
        return dict(id_reportante=501)
    if "FROM guia_o_baquiano" in sql:
        return dict(id_reportante=502)
    if "FROM incidencia i" in sql:
        return dict(estado=ESTADO_INCIDENCIA,
                    fecha_estimada_efectiva=FECHA_INCIDENCIA)
    return None


def sim_ejecutar(_rol, sentencias):
    global ESTADO_INCIDENCIA
    assert _rol in {"visitante", "institucion", "ente", "guia"}
    LOG.extend(sentencias)
    for sql, _ in sentencias:
        if "verificar_incidencia" in sql:
            ESTADO_INCIDENCIA = "activa"
        elif "cerrar_incidencia" in sql:
            ESTADO_INCIDENCIA = "resuelta"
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
    global ESCENARIO, ESTADO_INCIDENCIA

    assert app.test_client().get("/incidencias").status_code == 401

    c, _ = cliente()
    for escenario, etiqueta in (
        ("no_viable", "No viable"),
        ("restricciones", "Con restricciones"),
        ("viable", "Viable"),
    ):
        ESCENARIO = escenario
        respuesta = c.get("/reporte/rc-09?ruta=" + CLAVE_RUTA)
        assert respuesta.status_code == 200
        assert etiqueta in respuesta.get_data(as_text=True)
    ESCENARIO = "restricciones"
    texto = c.get("/reporte/rc-09?ruta=" + CLAVE_RUTA).get_data(as_text=True)
    assert "Alerta · incidencia vencida sin prórroga justificada" in texto
    assert "Viabilidad · RC-09" in texto
    assert "REPORTE RC-09 · VIABILIDAD" in texto
    assert "Carlos Mendoza" in texto
    assert "consulta del" in texto
    ESTADO_INCIDENCIA = "preliminar"
    texto = c.get("/reporte/rc-09?ruta=" + CLAVE_RUTA).get_data(as_text=True)
    assert "Preliminar" in texto
    ESTADO_INCIDENCIA = "activa"
    assert c.get("/reporte/rc-09?ruta=no-es-json").status_code == 400
    assert c.get("/incidencias").status_code == 302
    c, _ = cliente("guia")
    assert c.get("/reporte/rc-09?ruta=" + CLAVE_RUTA).status_code == 200
    respuesta = c.get("/reporte/rc-09?ruta=" + CLAVE_RUTA)
    texto = respuesta.get_data(as_text=True)
    assert "Viabilidad y alertas de ruta" in texto
    assert "Registrar como preliminar" not in texto
    respuesta = c.get("/incidencias/nueva?ruta=" + CLAVE_RUTA)
    assert respuesta.status_code == 200
    assert "Registrar como preliminar" in respuesta.get_data(as_text=True)
    c, _ = cliente("institucion")
    respuesta = c.get("/incidencias")
    assert respuesta.status_code == 200
    texto = respuesta.get_data(as_text=True)
    assert "Gestión de incidencias" in texto
    assert "Incidencias</a>" in texto
    assert "Viabilidad · RC-09" in texto
    assert "Seleccionar" in texto
    assert "Verificar y activar" not in texto
    respuesta = c.get("/incidencias?numero_reporte=4001")
    assert respuesta.status_code == 200
    assert "Actualizar severidad" in respuesta.get_data(as_text=True)
    assert "Registrar prórroga" in respuesta.get_data(as_text=True)

    c, token = cliente("visitante")
    deteccion = datetime.now().replace(second=0, microsecond=0)
    respuesta = c.post("/incidencias/accion/reportar", data={
        "csrf": token, "ruta": CLAVE_RUTA,
        "id_elemento_afectable": "999", "severidad": "media",
        "tipo_documento": "cédula", "numero_documento": "V-12345678",
        "fecha_hora_deteccion": deteccion.strftime("%Y-%m-%dT%H:%M"),
        "fecha_estimada_resolucion": date.today().isoformat(),
        "narrativa": "Elemento ajeno a la ruta",
    })
    assert respuesta.status_code == 302
    assert not any("INSERT INTO incidencia" in sql for sql, _ in LOG)
    assert "/incidencias/nueva" in respuesta.location

    c, token = cliente("visitante")
    deteccion = datetime.now().replace(second=0, microsecond=0)
    respuesta = c.post("/incidencias/accion/reportar", data={
        "csrf": token, "ruta": CLAVE_RUTA,
        "id_elemento_afectable": "72", "severidad": "media",
        "tipo_documento": "cédula", "numero_documento": "V-12345678",
        "fecha_hora_deteccion": deteccion.strftime("%Y-%m-%dT%H:%M"),
        "fecha_estimada_resolucion": date.today().isoformat(),
        "narrativa": "Obstrucción parcial",
    })
    assert respuesta.status_code == 302
    insert = next(sql for sql, _ in LOG if "INSERT INTO incidencia" in sql)
    assert "'preliminar'" in insert
    assert not any("DELETE FROM incidencia" in sql for sql, _ in LOG)
    assert "/incidencias/nueva" in respuesta.location

    ESTADO_INCIDENCIA = "preliminar"
    c, token = cliente("institucion")
    respuesta = c.get("/incidencias?numero_reporte=4001")
    parser = SelectOptionParser("funcionario")
    parser.feed(respuesta.get_data(as_text=True))
    assert len(parser.valores) == 1
    assert json.loads(parser.valores[0]) == [
        "G-20001234-1", "Carlos Mendoza"]
    respuesta = c.post("/incidencias/accion/verificar", data={
        "csrf": token, "numero_reporte": "4001", "severidad": "crítica",
        "funcionario": parser.valores[0],
    })
    assert respuesta.status_code == 302
    assert any("pkg_b2_gestion_incidencias.verificar_incidencia" in sql
               for sql, _ in LOG)
    assert ESTADO_INCIDENCIA == "activa"

    c, token = cliente("institucion")
    respuesta = c.post("/incidencias/accion/prorrogar", data={
        "csrf": token, "numero_reporte": "4001",
        "nueva_fecha_estimada": "2099-12-31",
        "justificacion": "Repuestos en traslado.",
    })
    assert respuesta.status_code == 302
    assert any("pkg_b2_gestion_incidencias.prorrogar_incidencia" in sql
               for sql, _ in LOG)

    c, token = cliente("institucion")
    respuesta = c.post("/incidencias/accion/actualizar-severidad", data={
        "csrf": token, "numero_reporte": "4001", "severidad": "crítica",
    })
    assert respuesta.status_code == 302
    assert any("UPDATE incidencia SET severidad=:severidad" in sql
               for sql, _ in LOG)

    ESTADO_INCIDENCIA = "preliminar"
    c, token = cliente("institucion")
    respuesta = c.post("/incidencias/accion/actualizar-severidad", data={
        "csrf": token, "numero_reporte": "4001", "severidad": "crítica",
    })
    assert respuesta.status_code == 302
    assert not any("UPDATE incidencia SET severidad=:severidad" in sql
                   for sql, _ in LOG)
    ESTADO_INCIDENCIA = "activa"

    c, token = cliente("institucion")
    respuesta = c.get("/incidencias?numero_reporte=4001")
    parser = SelectOptionParser("funcionario")
    parser.feed(respuesta.get_data(as_text=True))
    assert len(parser.valores) == 1
    respuesta = c.post("/incidencias/accion/cerrar", data={
        "csrf": token, "numero_reporte": "4001",
        "funcionario": parser.valores[0],
    })
    assert respuesta.status_code == 302
    assert any("pkg_b2_gestion_incidencias.cerrar_incidencia" in sql
               for sql, _ in LOG)
    print("F-09: pruebas basicas correctas")


if __name__ == "__main__":
    main()
