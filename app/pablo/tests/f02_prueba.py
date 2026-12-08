"""Pruebas ligeras de F-02 sin una conexion real a Oracle."""
import sys
from pathlib import Path

from flask import Flask, url_for

RAIZ = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RAIZ))

import oracledb  # noqa: E402
import run_pablo  # noqa: E402
from bloque2 import db, f02_consultas as consultas, f02_rutas as rutas  # noqa: E402

LOG = []
FALLAR = {}

HITOS_RUTA = [
    dict(nombre_estado="Distrito Capital", nombre_municipio="Libertador",
         nombre_ruta="Casco Histórico", duracion_estimada=2.5,
         nivel_dificultad="baja", mejor_horario_inicio="08:00",
         tipo="fija", categorias="Casco histórico, Monumento histórico",
         n_puntos=3, n_guias=1),
    dict(nombre_estado="Distrito Capital", nombre_municipio="Libertador",
         nombre_ruta="Ruta Centro Accesible", duracion_estimada=1.75,
         nivel_dificultad="baja", mejor_horario_inicio="09:00",
         tipo="dinamica", categorias="Casco histórico",
         n_puntos=4, n_guias=0),
]


def sim_consultar(rol, sql, binds=None):
    LOG.append((sql, dict(binds or {})))
    if "SELECT COUNT(*) AS total FROM ruta" in sql:
        return [{"total": len(HITOS_RUTA)}]
    if "FROM ruta r" in sql and "OFFSET" in sql:
        return HITOS_RUTA
    if "FROM estado" in sql:
        return [{"nombre_estado": "Distrito Capital"}]
    if "FROM municipio" in sql:
        return [{"nombre_municipio": "Libertador"}]
    if "FROM categoria" in sql:
        return [{"nombre_categoria": "Casco histórico"}]
    if "FROM guia_o_baquiano" in sql:
        return [dict(codigo_licencia="G-0231", rtn="RTN-04512",
                     tarifa_horaria=10, zona_asignada="Libertador")]
    if "FROM ruta r" in sql and "id_objeto_evaluable" not in sql and "WHERE r.nombre_estado" in sql:
        nombre = (binds or {}).get("r")
        tipo = "dinamica" if nombre == "Ruta Centro Accesible" else "fija"
        return [dict(nombre_estado="Distrito Capital", nombre_municipio="Libertador",
                     nombre_ruta=nombre or "Casco Histórico", duracion_estimada=2.5,
                     nivel_dificultad="baja", mejor_horario_inicio="08:00", tipo=tipo)]
    if "FROM tematiza" in sql:
        return [{"nombre_categoria": "Casco histórico"}]
    if "FROM compone" in sql:
        return [
            dict(orden=1, id_punto_de_ruta=2101, tipo="hito", nombre="Plaza Bolívar"),
            dict(orden=2, id_punto_de_ruta=2102, tipo="parada", nombre="Metro"),
            dict(orden=3, id_punto_de_ruta=2103, tipo="hito", nombre="Panteón"),
        ]
    if "FROM se_despliega" in sql:
        return [dict(nombre_via="Avenida Universidad", tipo="avenida",
                     condicion_terreno="Asfaltado", estado="habilitada")]
    if "FROM acompana" in sql:
        return []
    if "FROM recorrido_realizado" in sql:
        return []
    raise AssertionError("SQL no previsto: " + sql[:120])


def sim_una(rol, sql, binds=None):
    filas = sim_consultar(rol, sql, binds)
    return filas[0] if filas else None


def sim_ejecutar(rol, sentencias):
    LOG.extend(sentencias)
    return [1] * len(sentencias)


db.consultar, db.consultar_una, db.ejecutar = sim_consultar, sim_una, sim_ejecutar
consultas.db = db

app = run_pablo.crear_app()
app.config["TESTING"] = True


def cliente(rol="visitante"):
    c = app.test_client()
    with c.session_transaction() as s:
        s["id_cuenta"] = 1
        s["rol"] = rol
    c.get("/rutas")
    with c.session_transaction() as s:
        token = s["csrf"]
    LOG.clear()
    return c, token


def main():
    assert "b2_num" in app.jinja_env.filters
    assert "b2_fecha_hora" in app.jinja_env.filters
    with app.test_request_context("/rutas"):
        contexto = rutas.b2_contexto()
        assert set(contexto) == {"b2"}
        assert {"rol", "etiquetas_rol", "csrf_token", "url_con"} <= set(contexto["b2"])

    app_con_prefijo = Flask(__name__)
    app_con_prefijo.secret_key = app.secret_key
    app_con_prefijo.config["TESTING"] = True
    app_con_prefijo.register_blueprint(run_pablo.bloque2_bp, url_prefix="/b2")
    with app_con_prefijo.test_request_context():
        assert url_for("bloque2.rutas") == "/b2/rutas"
        assert url_for("bloque2.api_municipios") == "/b2/api/municipios"
    c_prefijo = app_con_prefijo.test_client()
    assert c_prefijo.get("/b2/rutas").status_code == 401
    with c_prefijo.session_transaction() as s:
        s["id_cuenta"] = 1
        s["rol"] = "invalido"
    assert c_prefijo.get("/b2/rutas").status_code == 401
    with c_prefijo.session_transaction() as s:
        s["rol"] = "administrador"
    assert c_prefijo.get("/b2/rutas").status_code == 403
    assert c_prefijo.get("/b2/reporte/rc-02").status_code == 403
    assert c_prefijo.get("/b2/rutas.csv").status_code == 403
    with c_prefijo.session_transaction() as s:
        s["rol"] = "visitante"
    respuesta = c_prefijo.get("/b2/rutas")
    assert respuesta.status_code == 200
    assert 'href="/b2/reporte/rc-02"' in respuesta.get_data(as_text=True)

    c, _ = cliente()
    r = c.get("/rutas")
    assert r.status_code == 200
    assert "Casco Histórico" in r.get_data(as_text=True)
    assert "Rutas encontradas (2)" in r.get_data(as_text=True)
    r = c.get("/rutas?orden=categoria")
    assert r.status_code == 200
    assert any("ORDER BY categorias" in sql for sql, _binds in LOG if isinstance(sql, str))
    r = c.get("/reporte/rc-02?categoria=Casco+histórico")
    assert r.status_code == 200
    assert "REPORTE RC-02" in r.get_data(as_text=True)
    assert "No registrado" in r.get_data(as_text=True)
    r = c.get("/rutas.csv")
    assert r.status_code == 200
    assert "text/csv" in r.content_type

    c, token = cliente("ente")
    r = c.post("/rol", data={"rol": "ente", "csrf": token, "next": "/rutas"})
    assert r.status_code == 404

    c, token = cliente("ente")
    r = c.post("/ruta/nueva", data={
        "csrf": token, "tipo": "fija", "e": "Distrito Capital",
        "m": "Libertador", "r": "Nueva Ruta", "duracion": "2",
        "horario": "08:00", "dificultad": "baja", "puntos": "2101|2102",
        "categorias": ["Casco histórico"],
    })
    assert r.status_code == 302
    assert any("MERGE INTO compone" in sql for sql, _binds in LOG
               if isinstance(sql, str))
    assert not any("pkg_b2_integridad" in sql for sql, _binds in LOG
                   if isinstance(sql, str))

    def sim_error_oracle(_rol, _sentencias):
        raise rutas.oracledb.Error("ORA-01031: insufficient privileges")

    db.ejecutar = sim_error_oracle
    try:
        r_err = c.post("/ruta/nueva", data={
            "csrf": token, "tipo": "fija", "e": "Distrito Capital",
            "m": "Libertador", "r": "Ruta Con Error", "duracion": "2",
            "horario": "08:00", "dificultad": "baja", "puntos": "2101|2102",
            "categorias": ["Casco histórico"],
        })
        assert r_err.status_code == 200
        html_err = r_err.get_data(as_text=True)
        assert "Nueva ruta fija" in html_err
        assert 'name="tipo" value="fija"' in html_err
    finally:
        db.ejecutar = sim_ejecutar

    c, token = cliente("visitante")
    r = c.post("/ruta/nueva", data={
        "csrf": token, "tipo": "dinamica", "e": "Distrito Capital",
        "m": "Libertador", "r": "Ruta de prueba", "duracion": "2",
        "horario": "08:00", "dificultad": "media", "puntos": "2101|2102",
        "tipo_documento": "cédula", "numero_documento": "123",
        "categorias": ["Casco histórico"],
    })
    assert r.status_code == 302
    assert any("pkg_b2_rutas.agregar_categoria" in sql for sql, _binds in LOG
               if isinstance(sql, str))

    c, token = cliente("ente")
    r = c.post("/ruta/accion/composicion-agregar", data={
        "csrf": token, "e": "Distrito Capital", "m": "Libertador",
        "r": "Casco Histórico", "id_punto_de_ruta": "2104", "orden": "2",
    })
    assert r.status_code == 302
    assert any("MERGE INTO compone" in sql for sql, _binds in LOG
               if isinstance(sql, str))

    c, token = cliente("ente")
    r = c.post("/ruta/accion/composicion-reordenar", data={
        "csrf": token, "e": "Distrito Capital", "m": "Libertador",
        "r": "Casco Histórico", "id_punto_de_ruta": "2102", "orden": "1",
    })
    assert r.status_code == 302
    assert any("MERGE INTO compone" in sql for sql, _binds in LOG
               if isinstance(sql, str))

    c, token = cliente("ente")
    r = c.post("/ruta/accion/composicion-quitar", data={
        "csrf": token, "e": "Distrito Capital", "m": "Libertador",
        "r": "Casco Histórico", "id_punto_de_ruta": "2103",
    })
    assert r.status_code == 302
    assert any("MERGE INTO compone" in sql for sql, _binds in LOG
               if isinstance(sql, str))

    c, _ = cliente("ente")
    r = c.get("/ruta", query_string={"e": "Distrito Capital",
                                     "m": "Libertador",
                                     "r": "Casco Histórico"})
    assert r.status_code == 200
    html_ruta = r.get_data(as_text=True)
    assert "composicion-reordenar" not in html_ruta
    assert ">Mover<" not in html_ruta

    c, token = cliente("ente")
    r = c.post("/ruta/accion/guia-agregar", data={
        "csrf": token, "e": "Distrito Capital", "m": "Libertador",
        "r": "Casco Histórico", "guia": "G-0231|RTN-04512",
    })
    assert r.status_code == 302
    assert any("INSERT INTO acompana" in sql for sql, _binds in LOG
               if isinstance(sql, str))

    c, token = cliente("visitante")
    r = c.post("/ruta/accion/guia-agregar", data={
        "csrf": token, "e": "Distrito Capital", "m": "Libertador",
        "r": "Ruta Centro Accesible", "guia": "G-0231|RTN-04512",
    })
    assert r.status_code == 302
    assert any("pkg_b2_rutas.agregar_guia" in sql for sql, _binds in LOG
               if isinstance(sql, str))

    c, token = cliente("visitante")
    r = c.post("/ruta/accion/recorrido", data={
        "csrf": token, "e": "Distrito Capital", "m": "Libertador",
        "r": "Casco Histórico", "tipo_documento": "cédula",
        "numero_documento": "123", "fecha_hora": "2025-01-02T08:30",
        "completado": "1",
    })
    assert r.status_code == 302
    assert any("INSERT INTO recorrido_realizado" in sql for sql, _binds in LOG
               if isinstance(sql, str))

    c, token = cliente("visitante")
    r = c.get("/ruta", query_string={"e": "Distrito Capital",
                                     "m": "Libertador",
                                     "r": "Casco Histórico"})
    assert r.status_code == 200
    assert "data-tabla-interactiva" in r.get_data(as_text=True)
    print("F-02: pruebas basicas correctas")


if __name__ == "__main__":
    main()
