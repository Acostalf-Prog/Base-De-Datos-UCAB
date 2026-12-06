"""Pruebas ligeras de F-02 sin una conexion real a Oracle."""
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RAIZ))

import oracledb  # noqa: E402
import run_pablo  # noqa: E402
from bloque2 import db, consultas, rutas  # noqa: E402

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
    if "FROM ruta r" in sql and "id_objeto_evaluable" not in sql and "WHERE r.nombre_estado" in sql:
        return [dict(nombre_estado="Distrito Capital", nombre_municipio="Libertador",
                     nombre_ruta="Casco Histórico", duracion_estimada=2.5,
                     nivel_dificultad="baja", mejor_horario_inicio="08:00", tipo="fija")]
    if "FROM tematiza" in sql:
        return [{"nombre_categoria": "Casco histórico"}]
    if "FROM compone" in sql:
        return [dict(orden=1, id_punto_de_ruta=2101, tipo="hito", nombre="Plaza Bolívar")]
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
    c.get("/rutas")
    with c.session_transaction() as s:
        s["rol"] = rol
        token = s["csrf"]
    LOG.clear()
    return c, token


def main():
    c, _ = cliente()
    r = c.get("/rutas")
    assert r.status_code == 200
    assert "Casco Histórico" in r.get_data(as_text=True)
    assert "Rutas encontradas (2)" in r.get_data(as_text=True)

    c, token = cliente("ente")
    r = c.post("/rol", data={"rol": "ente", "csrf": token, "next": "/rutas"})
    assert r.status_code == 302

    c, token = cliente("ente")
    r = c.post("/ruta/nueva", data={
        "csrf": token, "tipo": "fija", "e": "Distrito Capital",
        "m": "Libertador", "r": "Nueva Ruta", "duracion": "2",
        "horario": "08:00", "dificultad": "baja", "puntos": "2101|2102",
        "categorias": ["Casco histórico"],
    })
    assert r.status_code == 302

    c, token = cliente("visitante")
    r = c.get("/ruta", query_string={"e": "Distrito Capital",
                                     "m": "Libertador",
                                     "r": "Casco Histórico"})
    assert r.status_code == 200
    print("F-02: pruebas basicas correctas")


if __name__ == "__main__":
    main()
