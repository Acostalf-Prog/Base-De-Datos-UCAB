"""
Pruebas del módulo F-01 SIN base de datos: reemplazan la capa de acceso a Oracle por una simulada
y comprueban rutas, permisos por rol, CSRF, listas blancas, vínculos y mensajes de error.
Además verifican que cada llamada a PKG_HITO coincide con la firma del script 04.

Qué NO comprueban: el resultado real de las consultas. Eso lo verifica la ejecución con Oracle.

    python tests/prueba_f01.py
"""
import os
import re
import sys
from datetime import date
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RAIZ))

import oracledb  # noqa: E402

import run_manuel  # noqa: E402
from bloque1 import consultas, db, errores, rutas  # noqa: E402

# ------------------------------------------------------------------ base simulada
LOG = []          # (sql, binds)
FALLAR = {}       # fragmento de SQL -> excepción a lanzar
FILAS = {}        # fragmento de SQL -> filas afectadas que informa una sentencia de escritura (por defecto 1)
DEPENDIENTES = {}  # nombre de la tabla hija -> cantidad de dependientes que informa el conteo (por defecto 0)
HITOS = [dict(nombre_estado="Mérida", nombre_municipio="Libertador", nombre_parroquia="Milla",
              nombre_hito=f"Hito {i:02d}", estado_operativo="disponible", libre_acceso=i % 2,
              categorias="Plaza, Monumento", n_eventos=i % 3, calificacion=None if i % 4 == 0 else 4.5)
         for i in range(1, 24)]


class ErrOra:
    def __init__(self, codigo, mensaje, prefijo="ORA"):
        self.code = codigo
        # Oracle: «ORA-00942», python-oracledb: «DPY-6005» (code = 0 y sin ceros a la izquierda)
        self.full_code = f"ORA-{codigo:05d}" if prefijo == "ORA" else mensaje.split(":")[0]
        self.message = mensaje


def error_oracle(codigo, mensaje, prefijo="ORA"):
    return oracledb.DatabaseError(ErrOra(codigo, mensaje, prefijo))



LISTAS_F08 = {"estado": ["Distrito Capital", "Mérida <b>"], "municipio": ["Libertador", "Sucre"],
              "parroquia": ["Catedral", "Altagracia"], "categoria": ["Plaza", "Museo"]}


def sim_observatorio(s):
    if "AS rutas_afectadas" in s:
        return [dict(hitos=3, rutas=2, incidencias=3, rutas_afectadas=2)]
    if "AS en_restauracion" in s:
        return [dict(nombre_categoria="Plaza <i>", disponible=1, en_restauracion=0, clausurado=0, cerrado=0, total=1),
                dict(nombre_categoria="Monumento", disponible=1, en_restauracion=0, clausurado=1, cerrado=0, total=2)]
    if "AS brecha" in s:
        return [dict(nombre_categoria="Museo", n_hitos=0, n_rutas=0, brecha="Sin hitos ni rutas".ljust(30)),
                dict(nombre_categoria="Iglesia", n_hitos=1, n_rutas=0, brecha="Sin rutas".ljust(30))]
    if "AS custodia" in s:
        return [dict(numero_reporte=1, severidad="crítica", fecha_estimada_resolucion=date(2027, 1, 1),
                     tipo="via  ", elemento="Calle <b>Oeste</b> 2", nombre_municipio="Libertador",
                     nombre_parroquia=None, custodia=None, n_rutas=1, rutas="Casco Histórico (Libertador)"),
                dict(numero_reporte=4, severidad="media", fecha_estimada_resolucion=date(2027, 1, 5),
                     tipo="hito", elemento="Catedral de Caracas", nombre_municipio="Libertador",
                     nombre_parroquia="Catedral", custodia="Institución X", n_rutas=2,
                     rutas="Casco Histórico (Libertador); Centro Accesible (Libertador)"),
                dict(numero_reporte=7, severidad="baja", fecha_estimada_resolucion=date(2027, 1, 9),
                     tipo="hito", elemento="Panteón", nombre_municipio="Libertador",
                     nombre_parroquia="Altagracia", custodia=None, n_rutas=0, rutas=None)]
    if "FETCH FIRST 500" in s:
        return [dict(nombre_estado="Distrito Capital", nombre_municipio="Libertador", nombre_parroquia="Catedral",
                     nombre_hito="Plaza <u>Bolívar</u>", estado_operativo="disponible", instituciones="Institución X")]
    raise AssertionError("consulta del observatorio no prevista: " + s[:100])


# ---- F-04 · simulación de las consultas de evaluaciones
EVALUACIONES_RUTA = [dict(codigo_resena=f"RES-{i:04d}", fecha_emision=date(2026, 11, 30 - i),
                          calificacion=1 + i % 5, seguridad_percibida=1 + (i + 2) % 5,
                          opinion="Muy buena <script>alert(1)</script>" if i == 0 else f"Opinión {i}",
                          marca_verificacion=i % 2, visitante=f"Visitante{i} A.") for i in range(0, 14)]
VISITANTE_EXISTE = {"si": True}
INDICADORES = {"n": 14, "promedio": 3.0, "seguridad": 3.0, "verificadas": 7, "promedio_verif": 3.1, "seguridad_verif": 3.2}
RUTAS_TABLERO = [dict(id_objeto=501, nombre_estado="Distrito Capital", nombre_municipio="Libertador",
                      nombre_ruta="Casco Histórico", n=3, promedio=4.0, seguridad=3.0, verificadas=2),
                 dict(id_objeto=502, nombre_estado="Distrito Capital", nombre_municipio="Libertador",
                      nombre_ruta="Ruta Centro <Accesible>", n=3, promedio=2.33, seguridad=2.33, verificadas=2),
                 dict(id_objeto=503, nombre_estado="Mérida", nombre_municipio="Libertador",
                      nombre_ruta="Ruta sin evaluar", n=0, promedio=None, seguridad=None, verificadas=0)]


def sim_f04(s, binds):
    if "FROM ruta r LEFT JOIN evaluacion e" in s:
        return RUTAS_TABLERO
    if "FROM ruta r WHERE r.id_objeto_evaluable = :id" in s:
        if binds.get("id") == 999:
            return []
        return [dict(nombre_estado="Distrito Capital", nombre_municipio="Libertador",
                     nombre_ruta="Casco Histórico", duracion_estimada=3, nivel_dificultad="Media")]
    if "AVG(CASE WHEN marca_verificacion = 1" in s:
        return [INDICADORES]
    if s.startswith("SELECT COUNT(*) AS total FROM evaluacion e WHERE"):
        filas = [f for f in EVALUACIONES_RUTA if f["marca_verificacion"] == 1] \
            if "e.marca_verificacion = 1" in s else EVALUACIONES_RUTA
        return [{"total": len(filas)}]
    if "FROM evaluacion e JOIN visitante v" in s and "FETCH NEXT :cuantas" in s:
        filas = [f for f in EVALUACIONES_RUTA if f["marca_verificacion"] == 1] \
            if "e.marca_verificacion = 1" in s else EVALUACIONES_RUTA
        return filas[binds["desde"]:binds["desde"] + binds["cuantas"]]
    if s.startswith("SELECT nombres, apellidos FROM visitante"):
        return [dict(nombres="Ana María", apellidos="Pérez")] if VISITANTE_EXISTE["si"] else []
    if "FROM evaluacion e LEFT JOIN ruta r" in s:
        return [dict(codigo_resena="RES-0001", fecha_emision=date(2026, 9, 12), calificacion=5, seguridad_percibida=4,
                     opinion="Mi opinión <b>x</b>", marca_verificacion=1, tipo="ruta", objeto="Casco Histórico",
                     municipio="Libertador"),
                dict(codigo_resena="RES-0002", fecha_emision=date(2026, 9, 10), calificacion=3, seguridad_percibida=3,
                     opinion="Otra", marca_verificacion=0, tipo="hito", objeto="Plaza Bolívar", municipio="Libertador")]
    if s.startswith("SELECT codigo_resena, marca_verificacion FROM evaluacion"):
        return [dict(codigo_resena="RES-0049", marca_verificacion=CREADA["marca"])]
    return None


CREADA = {"marca": 1}


def sim_consultar(rol, sql, binds=None):
    LOG.append((sql, dict(binds or {})))
    for frag, exc in FALLAR.items():
        if frag in sql:
            raise exc
    s = " ".join(sql.split())
    f04 = sim_f04(s, binds or {})                           # F-04 · evaluaciones de una ruta
    if f04 is not None:
        return f04
    if s.startswith("WITH hitos_t AS"):                    # F-08 · observatorio territorial
        return sim_observatorio(s)
    m = re.match(r"SELECT COUNT\(\*\) AS n FROM (\w+) d WHERE", s)
    if m:                                                   # CRUD-08 · dependientes de un registro
        return [{"n": DEPENDIENTES.get(m.group(1), 0)}]
    m = re.match(r"SELECT x\.(\w+) AS nombre, (.*) FROM (\w+) x", s)
    if m:                                                   # CRUD-08 · listado de un catálogo
        nombres = LISTAS_F08.get(m.group(3), ["Uno <b>", "Dos"])
        hijas = re.findall(r"FROM (\w+) d WHERE", m.group(2))
        return [dict({"nombre": n}, **{f"dep{j}": DEPENDIENTES.get(h, 0) if i == 0 else 0
                                      for j, h in enumerate(hijas)}) for i, n in enumerate(nombres)]
    if s.startswith("WITH base AS"):                       # F-05 · realidad aumentada
        if "COUNT(*) AS total FROM calculo" in s:
            return [{"total": 12}]
        def fila(i):
            return dict(nombre_estado="Distrito Capital", nombre_municipio="Libertador",
                        nombre_parroquia="Catedral", nombre_hito=f"Hito RA {i:02d} <b>",
                        latitud=10.5062, longitud=-66.9147, altitud_sobre_suelo=1.5, azimut=45,
                        inclinacion=10, rotacion=0, identificador_recurso_3d="modelo_plaza",
                        radio_activacion_m=50, escala=1, distancia=35.2 + i)
        if "FETCH NEXT" in s:
            d = (binds or {}).get("desde", 0)
            return [fila(i) for i in range(d, min(d + 10, 12))]
        return [fila(0)]
    if s.startswith("SELECT nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito FROM hito ORDER BY"):
        return [dict(nombre_estado="Mérida", nombre_municipio="Libertador", nombre_parroquia="Milla",
                     nombre_hito="Hito 01")]
    if s.startswith("SELECT COUNT(*) AS total FROM hito"):
        return [{"total": len(HITOS)}]
    if "FROM hito h" in s and "LISTAGG" in s:
        d, c = (binds or {}).get("desde", 0), (binds or {}).get("cuantas", len(HITOS))
        return HITOS[d:d + c] if "OFFSET" in s else HITOS
    if "FROM hito h WHERE" in s and "id_objeto_evaluable" in s:
        return [dict(nombre_estado="Mérida", nombre_municipio="Libertador", nombre_parroquia="Milla",
                     nombre_hito="Hito 01", latitud=8.5897, longitud=-71.1561, elevacion=1640,
                     estado_operativo="disponible", libre_acceso=0, id_objeto_evaluable=7)]
    if "FROM estado ORDER" in s:
        return [{"nombre_estado": "Mérida"}, {"nombre_estado": "Lara"}]
    if "FROM municipio" in s:
        return [{"nombre_municipio": "Libertador"}]
    if "FROM parroquia" in s:
        return [{"nombre_parroquia": "Milla"}]
    if "FROM categoria ORDER" in s:
        return [{"nombre_categoria": "Plaza"}, {"nombre_categoria": "Monumento"}, {"nombre_categoria": "Museo"}]
    if "FROM hito_horario_visita" in s:
        return [{"hora_apertura": "08:00", "hora_cierre": "17:00"}]
    if "FROM clasifica c WHERE" in s:
        return [{"nombre_categoria": "Plaza"}, {"nombre_categoria": "Monumento"}]
    if "FROM custodia" in s:
        return [{"rif_institucion": "G-20000001-0"}]
    if "FROM evento e WHERE" in s:
        return [dict(nombre_evento="Feria <b>del sol</b>", fecha_inicio=date(2026, 12, 20),
                     fecha_fin=date(2026, 12, 22), situacion="próximo")]
    if "FROM anclaje_de_ra" in s:
        return [dict(latitud=8.5897, longitud=-71.1561, altitud_sobre_suelo=2, azimut=90, inclinacion=0,
                     rotacion=0, identificador_recurso_3d="asset://plaza", radio_activacion_m=30, escala=1)]
    if "GROUP BY calificacion" in s:
        return [dict(calificacion=5, n=2), dict(calificacion=4, n=1)]
    if "FROM evaluacion WHERE" in s and "COUNT(*) AS n" in s:
        return [dict(n=3, promedio=4.33, seguridad=4, verificadas=2)]
    if "FROM evaluacion WHERE" in s:
        return [dict(codigo_resena="R1", fecha_emision=date(2026, 11, 1), opinion="Excelente <script>x</script>",
                     marca_verificacion=1, calificacion=5, seguridad_percibida=4)]
    if "JOIN compone" in s:
        return [dict(nombre_estado="Mérida", nombre_municipio="Libertador", nombre_ruta="Ruta del Sol",
                     duracion_estimada=3, nivel_dificultad="Media", orden=2)]
    if "v_b1_violaciones" in s:
        return []
    raise AssertionError("SQL no previsto por la simulación: " + s[:120])


def sim_una(rol, sql, binds=None):
    filas = sim_consultar(rol, sql, binds)
    return filas[0] if filas else None


def sim_ejecutar(rol, sentencias):
    for sql, binds in sentencias:
        LOG.append((sql, dict(binds or {})))
        for frag, exc in FALLAR.items():
            if frag in sql:
                raise exc
    for frag, n in FILAS.items():
        if any(frag in sql for sql, _b in sentencias):
            return [n] * len(sentencias)
    return [1] * len(sentencias)


db.consultar, db.consultar_una, db.ejecutar = sim_consultar, sim_una, sim_ejecutar
consultas.db = db

# ------------------------------------------------------------------ utilidades de prueba
app = run_manuel.crear_app()
app.config["TESTING"] = False   # para que los manejadores de error se ejecuten como en producción
resultados = []


def prueba(nombre):
    def deco(fn):
        try:
            LOG.clear(); FALLAR.clear(); FILAS.clear(); DEPENDIENTES.clear()
            fn()
            resultados.append((True, nombre))
        except Exception as exc:          # noqa: BLE001
            resultados.append((False, f"{nombre}  ->  {type(exc).__name__}: {exc}"))
        return fn
    return deco


DOC_SESION = ("cédula", "V-28456123")      # documento de la cuenta de visitante autenticada


def cliente(rol="visitante", documento=True):
    c = app.test_client()
    guardado = dict(FALLAR); FALLAR.clear()
    with c.session_transaction() as s:                 # sesión autenticada (la escribe el inicio de sesión real)
        s["id_cuenta"] = 1
        s["rol"] = rol
        if rol == "visitante" and documento:                # el inicio de sesión real guarda la identidad de la cuenta
            s["tipo_documento"], s["numero_documento"] = DOC_SESION
        s["csrf"] = token = "token-de-prueba"          # el formulario real lo crea al dibujarse
    FALLAR.update(guardado)
    LOG.clear()
    return c, token


def sqls():
    return [s for s, _ in LOG]


def buscar(fragmento):
    """Última sentencia capturada que contiene el fragmento."""
    return [(s, b) for s, b in LOG if fragmento in s][-1]


# ------------------------------------------------------------------ pruebas
@prueba("Listado: 200, 10 filas, paginación y enlaces de orden")
def _():
    c, _t = cliente()
    r = c.get("/hitos")
    h = r.get_data(as_text=True)
    assert r.status_code == 200
    assert "Mostrando 1–10 de 23" in h, "conteo"
    assert h.count("/hito?e=") == 10, "10 enlaces a fichas"
    assert "pagina=2" in h and "orden=eventos" in h
    assert "Registrar hito" not in h, "el visitante no ve «Registrar hito»"


@prueba("Listado: página 3 muestra las 3 últimas filas; página fuera de rango se corrige")
def _():
    c, _t = cliente()
    assert "Mostrando 21–23 de 23" in c.get("/hitos?pagina=3").get_data(as_text=True)
    assert "Mostrando 21–23 de 23" in c.get("/hitos?pagina=999").get_data(as_text=True)
    assert "Mostrando 1–10 de 23" in c.get("/hitos?pagina=abc").get_data(as_text=True)


@prueba("Seguridad: orden y tamaño inválidos usan valores por defecto; nada del usuario entra al SQL")
def _():
    c, _t = cliente()
    ataque = "x'; DROP TABLE hito;--"
    r = c.get("/hitos", query_string={"orden": ataque, "dir": "desc;--", "tamano": "9999", "q": ataque,
                                      "estado": ataque, "categoria": ataque})
    assert r.status_code == 200
    for sql in sqls():
        assert "DROP" not in sql and "x'" not in sql, "texto del usuario dentro del SQL"
    listado = [s for s, _b in LOG if "OFFSET" in s][0]
    assert "ORDER BY UPPER(h.nombre_hito) ASC" in listado
    binds = [b for s, b in LOG if "OFFSET" in s][0]
    assert binds["cuantas"] == 10 and binds["q"].startswith("%X'; DROP")


@prueba("Búsqueda: % y _ se escapan; tildes se ignoran")
def _():
    c, _t = cliente()
    c.get("/hitos", query_string={"q": "100%_mérida"})
    binds = [b for s, b in LOG if "OFFSET" in s][0]
    assert binds["q"] == "%100\\%\\_MERIDA%", binds["q"]


@prueba("Filtros combinados generan los predicados esperados")
def _():
    c, _t = cliente()
    c.get("/hitos", query_string={"estado": "Mérida", "categoria": "Plaza", "estado_op": "disponible",
                                  "acceso": "0", "proximos": "1", "orden": "eventos", "dir": "desc"})
    sql, binds = [(s, b) for s, b in LOG if "OFFSET" in s][0]
    for frag in ("h.nombre_estado = :estado", "c2.nombre_categoria = :categoria",
                 "h.estado_operativo = :estado_op", "h.libre_acceso = :acceso", "e2.fecha_fin >= TRUNC(SYSDATE)",
                 "ORDER BY n_eventos DESC NULLS LAST"):
        assert frag in sql, frag
    assert binds["acceso"] == 0


@prueba("CSV: BOM, separador «;» y todas las filas")
def _():
    c, _t = cliente()
    r = c.get("/hitos.csv")
    assert r.status_code == 200 and r.mimetype == "text/csv"
    texto = r.get_data(as_text=True)
    assert texto.startswith("﻿Hito;Estado;")
    assert len(texto.strip().splitlines()) == 1 + 23
    assert "Libre acceso" in texto and "Con horario" in texto


@prueba("Sesión: sin inicio de sesión toda ruta responde 401 (nunca se asume «visitante») y la página de error se dibuja")
def _():
    c = app.test_client()
    for ruta in ("/hitos", "/hitos.csv", "/evaluaciones", "/auditoria", "/observatorio", "/ra/cercanos"):
        r = c.get(ruta)
        h = r.get_data(as_text=True)
        assert r.status_code == 401, f"{ruta} -> {r.status_code}"
        assert "Inicio de sesión requerido" in h and "sin sesión" in h, ruta
    assert LOG == [], "sin sesión no debe llegar ninguna consulta a Oracle"


@prueba("Sesión: un rol inválido, sin id_cuenta, o de otro bloque (comercio/guía) no entra")
def _():
    c = app.test_client()
    with c.session_transaction() as s:
        s["rol"] = "institucion"                      # rol sin id_cuenta: una sesión no autenticada
    assert c.get("/hitos").status_code == 401
    with c.session_transaction() as s:
        s["id_cuenta"] = 1; s["rol"] = "superadmin"
    assert c.get("/hitos").status_code == 401
    import config as _cfg
    previo = dict(_cfg.CUENTAS)
    _cfg.CUENTAS.update({"comercio": "app_comercio", "guia": "app_guia"})   # como en la configuración compartida
    try:
        for rol in ("comercio", "guia"):
            with c.session_transaction() as s:
                s["id_cuenta"] = 1; s["rol"] = rol
            r = c.get("/hitos")
            assert r.status_code == 403 and "Acceso no permitido" in r.get_data(as_text=True), rol
    finally:
        _cfg.CUENTAS.clear(); _cfg.CUENTAS.update(previo)
    assert LOG == []


@prueba("Sin selector de rol: no existe /rol y ninguna página incluye un formulario para elegir actor")
def _():
    c, token = cliente("institucion")
    assert c.post("/rol", data={"rol": "ente", "csrf": token}).status_code in (404, 405)
    for rol in ("visitante", "institucion", "ente", "administrador"):
        c, _t = cliente(rol)
        h = c.get("/hitos").get_data(as_text=True)
        assert "rol-sel" not in h and 'name="rol"' not in h and "cambiar_rol" not in h, rol
        assert "Actor: <strong>" in h, rol


@prueba("CSRF: un POST sin token se rechaza (400); con el token de la sesión sigue su curso")
def _():
    c, token = cliente("visitante")
    assert c.post("/evaluaciones/publicar", data={}).status_code == 400
    r = c.post("/evaluaciones/publicar", data={"csrf": token})
    assert r.status_code in (302, 200), r.status_code


K = {"e": "Mérida", "m": "Libertador", "p": "Milla", "h": "Hito 01"}


@prueba("Ficha como visitante: sin custodia, sin gestión, con escape de HTML")
def _():
    c, _t = cliente("visitante")
    r = c.get("/hito", query_string=K)
    h = r.get_data(as_text=True)
    assert r.status_code == 200
    assert not any("custodia" in s.lower() for s in sqls()), "el visitante no debe consultar CUSTODIA"
    assert "Gestión del hito" not in h and "G-20000001-0" not in h
    assert "&lt;b&gt;del sol" in h and "<script>x" not in h, "escape de HTML"
    assert "Ruta del Sol" in h and "4,33" in h and "verificada" in h


@prueba("Ficha como institución: gestión y custodia visibles")
def _():
    c, _t = cliente("institucion")
    h = c.get("/hito", query_string=K).get_data(as_text=True)
    assert "Gestión del hito" in h and "G-20000001-0" in h
    assert 'name="csrf"' in h and "horario-quitar" in h


@prueba("Ficha como ente: custodia visible, sin gestión")
def _():
    c, _t = cliente("ente")
    h = c.get("/hito", query_string=K).get_data(as_text=True)
    assert "G-20000001-0" in h and "Gestión del hito" not in h


@prueba("Ficha: rutas se degradan si las tablas del Bloque 2 no existen (ORA-00942)")
def _():
    FALLAR["JOIN compone"] = error_oracle(942, "ORA-00942: table or view does not exist")
    c, _t = cliente()
    r = c.get("/hito", query_string=K)
    assert r.status_code == 200 and "Esta sección se activa" in r.get_data(as_text=True)


@prueba("Ficha: otro error de Oracle en las rutas NO se oculta")
def _():
    FALLAR["JOIN compone"] = error_oracle(1555, "ORA-01555: snapshot too old")
    c, _t = cliente()
    assert c.get("/hito", query_string=K).status_code == 500


@prueba("Ficha: hito inexistente o clave incompleta -> 404")
def _():
    c, _t = cliente()
    assert c.get("/hito", query_string={"e": "x"}).status_code == 404
    orig = db.consultar_una
    db.consultar_una = lambda *a, **k: None
    try:
        assert c.get("/hito", query_string=K).status_code == 404
    finally:
        db.consultar_una = orig


@prueba("Oracle apagado: página amable con estado 503")
def _():
    FALLAR["COUNT(*) AS total"] = error_oracle(0, "DPY-6005: cannot connect to database", "DPY")
    c, _t = cliente()
    r = c.get("/hitos")
    assert r.status_code == 503 and "docker start oracle-rutas" in r.get_data(as_text=True)


@prueba("Gestión: visitante y ente no pueden operar (no se toca la base)")
def _():
    for rol in ("visitante", "ente"):
        c, token = cliente(rol)
        LOG.clear()
        r = c.post("/hito/accion/estado", data=dict(K, csrf=token, estado_operativo="disponible"))
        assert r.status_code == 302
        assert not sqls(), f"{rol}: no debía ejecutar SQL"
        assert c.get("/hito/nuevo").status_code == 302


@prueba("Gestión: cambiar estado operativo -> UPDATE con variables enlazadas")
def _():
    c, token = cliente("institucion")
    r = c.post("/hito/accion/estado", data=dict(K, csrf=token, estado_operativo="en restauración"),
               follow_redirects=True)
    assert "actualizado a «en restauración»" in r.get_data(as_text=True)
    sql, binds = buscar("UPDATE hito SET estado_operativo")
    assert sql.startswith("UPDATE hito SET estado_operativo = :eo") and binds["eo"] == "en restauración"


@prueba("Gestión: la regla RR-02 de Oracle llega al usuario como mensaje claro")
def _():
    FALLAR["cambiar_libre_acceso"] = error_oracle(
        20002, "ORA-20002: RR-02: un hito que no es de libre acceso debe tener al menos un horario.\nORA-06512: at ...")
    c, token = cliente("institucion")
    r = c.post("/hito/accion/acceso", data=dict(K, csrf=token, libre_acceso="0"), follow_redirects=True)
    h = r.get_data(as_text=True)
    assert "RR-02: un hito que no es de libre acceso" in h and "ORA-06512" not in h


@prueba("Gestión: CHECK de coordenadas (ORA-02290) se traduce a RR-01")
def _():
    FALLAR["UPDATE hito SET latitud"] = error_oracle(
        2290, "ORA-02290: check constraint (RUTAS.CK_HITO_COORDENADAS) violated")
    c, token = cliente("institucion")
    r = c.post("/hito/accion/coordenadas", data=dict(K, csrf=token, latitud="95", longitud="-66,5", elevacion="900"),
               follow_redirects=True)
    assert "RR-01" in r.get_data(as_text=True)
    binds = buscar("UPDATE hito SET latitud")[1]
    assert str(binds["lon"]) == "-66.5", "la coma decimal se convierte"


@prueba("Gestión: Oracle niega por privilegio (ORA-41900) -> mensaje de permiso")
def _():
    FALLAR["DELETE FROM evento"] = error_oracle(41900, "ORA-41900: missing DELETE privilege on RUTAS.EVENTO")
    c, token = cliente("institucion")
    r = c.post("/hito/accion/evento-eliminar", data=dict(K, csrf=token, nombre_evento="X", fecha_inicio="2027-01-05"), follow_redirects=True)
    assert "no tiene permiso" in r.get_data(as_text=True)


@prueba("Gestión: crear evento valida fechas y envía objetos date")
def _():
    c, token = cliente("institucion")
    c.post("/hito/accion/evento-crear", data=dict(K, csrf=token, nombre_evento="Feria", fecha_inicio="2027-01-10",
                                                   fecha_fin="2027-01-12"))
    assert buscar("INSERT INTO evento")[1]["ini"] == date(2027, 1, 10)
    LOG.clear()
    r = c.post("/hito/accion/evento-crear", data=dict(K, csrf=token, nombre_evento="Feria", fecha_inicio="10/01/2027",
                                                       fecha_fin="2027-01-12"), follow_redirects=True)
    assert "no es una fecha válida" in r.get_data(as_text=True) and not any("INSERT" in x for x in sqls())


@prueba("Gestión: eliminar hito redirige al listado")
def _():
    c, token = cliente("institucion")
    r = c.post("/hito/accion/eliminar", data=dict(K, csrf=token))
    assert r.headers["Location"].endswith("/hitos")
    assert "pkg_hito.eliminar" in LOG[-1][0]


@prueba("Acción desconocida -> 404")
def _():
    c, token = cliente("institucion")
    assert c.post("/hito/accion/borrar-todo", data=dict(K, csrf=token)).status_code == 404


@prueba("Registrar hito: arma 'HH:MM-HH:MM|...' y llama a PKG_HITO.REGISTRAR")
def _():
    c, token = cliente("institucion")
    datos = {"csrf": token, "e": "Mérida", "m": "Libertador", "p": "Milla", "h": "Hito nuevo",
             "latitud": "8,5897", "longitud": "-71.1561", "elevacion": "1640", "estado_operativo": "disponible",
             "libre_acceso": "0", "hor_ap_1": "07:00", "hor_ci_1": "12:00", "hor_ap_2": "15:00", "hor_ci_2": "18:00"}
    r = c.post("/hito/nuevo", data={**datos, "categorias": ["Plaza", "Museo"]})
    assert r.status_code == 302
    sql, b = LOG[-1]
    assert "pkg_hito.registrar" in sql
    assert b["hor"] == "07:00-12:00|15:00-18:00" and b["cats"] == "Plaza|Museo" and b["libre"] == 0
    assert str(b["lat"]) == "8.5897"


@prueba("Registrar hito: horario incompleto o número inválido muestran error y conservan lo escrito")
def _():
    c, token = cliente("institucion")
    base = {"csrf": token, "e": "Mérida", "m": "Libertador", "p": "Milla", "h": "Hito X", "latitud": "8.5",
            "longitud": "-71", "elevacion": "10", "estado_operativo": "disponible", "libre_acceso": "0"}
    r = c.post("/hito/nuevo", data={**base, "hor_ap_1": "07:00"})
    h = r.get_data(as_text=True)
    assert r.status_code == 200 and "falta la hora de apertura o la de cierre" in h and 'value="Hito X"' in h
    r = c.post("/hito/nuevo", data={**base, "latitud": "abc"})
    assert "debe ser un número" in r.get_data(as_text=True)
    assert not [s for s in sqls() if "registrar" in s]



@prueba("Advertencia geográfica: dentro, fuera, signo omitido, invertidas")
def _():
    from bloque1 import geografia
    assert geografia.advertencia(10.5, -66.9) is None
    assert geografia.advertencia(0.7, -66.0) is None and geografia.advertencia(15.7, -63.6) is None  # Amazonas, Isla de Aves
    assert "falta el signo negativo" in geografia.advertencia(10.5, 66.9)
    assert "invertidas" in geografia.advertencia(-66.9, 10.5)
    assert "signo de la latitud" in geografia.advertencia(-10.5, -66.9)
    t = geografia.advertencia(40.4, -3.7)
    assert t and "fuera del rectángulo" in t and "se guardó" in t
    assert "se guardó" not in geografia.advertencia(40.4, -3.7, guardado=False)


@prueba("Registrar con coordenadas fuera de Venezuela: se guarda y muestra advertencia")
def _():
    c, token = cliente("institucion")
    datos = {"csrf": token, "e": "Mérida", "m": "Libertador", "p": "Milla", "h": "Hito lejano", "latitud": "40.4",
             "longitud": "-3.7", "elevacion": "650", "estado_operativo": "disponible", "libre_acceso": "1",
             "categorias": ["Plaza"]}
    r = c.post("/hito/nuevo", data=datos, follow_redirects=True)
    h = r.get_data(as_text=True)
    assert "registrado correctamente" in h and "aviso-advertencia" in h and "fuera del rectángulo" in h
    assert any("pkg_hito.registrar" in x for x in sqls()), "debe guardarse: la advertencia no bloquea"


@prueba("Registrar con coordenadas dentro de Venezuela: sin advertencia")
def _():
    c, token = cliente("institucion")
    datos = {"csrf": token, "e": "Mérida", "m": "Libertador", "p": "Milla", "h": "Hito cercano", "latitud": "8.59",
             "longitud": "-71.15", "elevacion": "1640", "estado_operativo": "disponible", "libre_acceso": "1",
             "categorias": ["Plaza"]}
    h = c.post("/hito/nuevo", data=datos, follow_redirects=True).get_data(as_text=True)
    assert "registrado correctamente" in h and "fuera del rectángulo" not in h


@prueba("Cambiar coordenadas fuera de Venezuela: guarda y advierte")
def _():
    c, token = cliente("institucion")
    h = c.post("/hito/accion/coordenadas", data=dict(K, csrf=token, latitud="10.5", longitud="66.9", elevacion="5"),
               follow_redirects=True).get_data(as_text=True)
    assert "actualizadas" in h and "falta el signo negativo" in h


@prueba("Ficha de un hito fuera del rectángulo muestra aviso permanente")
def _():
    orig = db.consultar_una
    def fuera(rol, sql, binds=None):
        fila = orig(rol, sql, binds)
        if fila and "latitud" in fila and "id_objeto_evaluable" in fila:
            fila = dict(fila, latitud=40.4, longitud=-3.7)
        return fila
    db.consultar_una = fuera
    try:
        c, _t = cliente()
        h = c.get("/hito", query_string=K).get_data(as_text=True)
        assert "aviso-advertencia" in h and "se guardó" not in h
    finally:
        db.consultar_una = orig


@prueba("Auditoría: solo institución y ente")
def _():
    c, _t = cliente("visitante")
    assert c.get("/auditoria").status_code == 302
    c, _t = cliente("ente")
    assert "Sin incumplimientos" in c.get("/auditoria").get_data(as_text=True)


@prueba("API de territorio responde JSON")
def _():
    c, _t = cliente()
    assert c.get("/api/municipios?estado=Mérida").get_json() == ["Libertador"]
    assert c.get("/api/parroquias?estado=Mérida&municipio=Libertador").get_json() == ["Milla"]


@prueba("Ventana de paginación con puntos suspensivos")
def _():
    assert rutas._ventana(1, 3) == [1, 2, 3]
    assert rutas._ventana(10, 20) == [1, None, 8, 9, 10, 11, 12, None, 20]


@prueba("Traducción de errores de Oracle")
def _():
    t, tipo = errores.mensaje_amigable(error_oracle(1, "ORA-00001: unique constraint (RUTAS.PK_HITO) violated"))
    assert "Ya existe un hito" in t and tipo == "regla"
    t, tipo = errores.mensaje_amigable(error_oracle(2292, "ORA-02292: integrity constraint (RUTAS.FK_X) violated - child record found"))
    assert "No se puede eliminar" in t
    t, tipo = errores.mensaje_amigable(error_oracle(1017, "ORA-01017: invalid credential"))
    assert tipo == "conexion" and "RUTAS_CLAVE_APP" in t
    t, tipo = errores.mensaje_amigable(error_oracle(12541, "ORA-12541: no listener"))
    assert tipo == "conexion"
    t, tipo = errores.mensaje_amigable(error_oracle(6550, "PLS-00201: identifier 'PKG_HITO' must be declared"))
    assert tipo == "permiso"
    t, tipo = errores.mensaje_amigable(error_oracle(0, "DPY-4005: timed out waiting for the pool to become available", "DPY"))
    assert tipo == "conexion" and "tardó demasiado" in t
    t, tipo = errores.mensaje_amigable(error_oracle(0, "DPY-4024: call timeout of 15000 ms exceeded", "DPY"))
    assert tipo == "conexion" and "tardó demasiado" in t


@prueba("Integración: el módulo no pisa nombres globales de otros módulos")
def _():
    app = run_manuel.crear_app()
    assert "num" not in app.jinja_env.filters and "fecha" not in app.jinja_env.filters
    assert "coord" not in app.jinja_env.filters
    assert {"b1_num", "b1_fecha", "b1_coord"} <= set(app.jinja_env.filters)
    assert not app.template_context_processors[None][1:], "contexto registrado a nivel de toda la aplicación"
    for f in (RAIZ / "bloque1" / "templates" / "bloque1").glob("*.html"):
        assert not re.search(r"\|(num|fecha|coord)\b", f.read_text(encoding="utf-8")), f.name


# ------------------------------------------------------------------ firma de PKG_HITO (script 04)
@prueba("Cada llamada a PKG_HITO coincide con la firma del script 04")
def _():
    ruta04 = RAIZ.parent.parent / "db" / "manuel" / "04_manuel_plsql.sql"
    if not ruta04.exists():
        resultados.append((True, "  (omitida: no se encontró db/manuel/04_manuel_plsql.sql)"))
        return
    spec = ruta04.read_text(encoding="utf-8").split("END pkg_hito;")[0]
    firmas = {}
    for m in re.finditer(r"PROCEDURE\s+(\w+)\s*\((.*?)\)\s*;", spec, re.S):
        firmas[m.group(1).lower()] = len(re.findall(r"\bp_\w+\s+IN\b", m.group(2)))
    codigo = (RAIZ / "bloque1" / "consultas.py").read_text(encoding="utf-8")
    llamadas = re.findall(r"pkg_hito\.(\w+)\(([^)]*)\)", codigo)
    assert llamadas, "no se hallaron llamadas"
    for nombre, args in llamadas:
        assert nombre in firmas, f"procedimiento inexistente: {nombre}"
        n = len([a for a in args.split(",") if a.strip()])
        assert n == firmas[nombre], f"{nombre}: {n} argumentos en la app, {firmas[nombre]} en el paquete"



# ------------------------------------------------------------------ F-05 · realidad aumentada (M-05)
ORIGEN = {"lat": "10.5061", "lon": "-66.9146", "elev": "920"}
KA = dict(K, lat="10.5062", lon="-66.9147", alt="1.5")
DATOS_ANCLAJE = dict(latitud="10.5062", longitud="-66.9147", altitud_sobre_suelo="1.5", azimut="45",
                     inclinacion="10", rotacion="0", identificador_recurso_3d="modelo_plaza_bolivar",
                     radio_activacion_m="50", escala="1.0")


@prueba("F-05: /ra redirige a /ra/cercanos y sin parámetros solo muestra el formulario")
def _():
    c, _t = cliente()
    r = c.get("/ra?lat=1&lon=2&elev=3")
    assert r.status_code == 302 and "/ra/cercanos" in r.headers["Location"]
    LOG.clear()
    h = c.get("/ra/cercanos").get_data(as_text=True)
    assert 'name="lat"' in h and 'name="lon"' in h and 'name="elev"' in h
    assert "Consultar hitos cercanos" in h
    assert 'name="radio"' not in h, "la Entrega 1 solo pide latitud, longitud y elevación"
    assert not [x for x in sqls() if "anclaje_de_ra" in x]


@prueba("F-05: consulta (solo lat/lon/elev), criterio distancia <= radio de activación, dos tablas y ficha")
def _():
    c, _t = cliente()
    h = c.get("/ra/cercanos", query_string=ORIGEN).get_data(as_text=True)
    sql, binds = buscar("FETCH NEXT")
    assert set(binds) == {"lat", "lon", "elev", "desde", "cuantas"}, binds
    assert binds["lat"] == 10.5061 and binds["lon"] == -66.9146 and binds["elev"] == 920.0
    assert "distancia <= radio_activacion_m" in sql, "solo anclajes cuyo radio alcanza la posición"
    assert "ASIN" in sql and "SQRT" in sql and not re.search(r"\b(SDO|ST)_\w+\s*\(", sql.upper()), \
        "solo funciones numéricas estándar, sin extensiones espaciales"
    assert "Hitos cercanos con anclaje de realidad aumentada (12)" in h
    assert "Orientación de cada anclaje" in h and "Abrir ficha del hito (F-01)" in h
    assert "Vista de cámara con reconstrucción 3D" in h
    assert "Distancia (m)" in h and "Recurso 3D" in h and "Radio (m)" in h and "Azimut" in h and "Rotación" in h
    assert "Hito RA 00 &lt;b&gt;" in h and "Hito RA 00 <b>" not in h, "escape HTML"
    assert h.count("/hito?e=") >= 10 and "pagina=2" in h
    assert "Gestión de anclajes de realidad aumentada" not in h, "el visitante no ve la gestión"
    h2 = c.get("/ra/cercanos", query_string=dict(ORIGEN, pagina="2")).get_data(as_text=True)
    assert "Hito RA 11" in h2 and "Hito RA 09" not in h2


@prueba("F-05: coma decimal aceptada; orden por columna con lista blanca")
def _():
    c, _t = cliente()
    c.get("/ra/cercanos", query_string=dict(ORIGEN, lat="10,5061", orden="radio", dir="desc"))
    sql, binds = buscar("FETCH NEXT")
    assert binds["lat"] == 10.5061 and "ORDER BY radio_activacion_m DESC" in sql


@prueba("F-05: validación de entradas (rangos, números, vacíos) sin tocar la base")
def _():
    c, _t = cliente()
    casos = [({"lat": "91", "lon": "-66", "elev": "10"}, "latitud"),
             ({"lat": "10", "lon": "-181", "elev": "10"}, "longitud"),
             ({"lat": "10", "lon": "-66", "elev": "99999"}, "elevación"),
             ({"lat": "abc", "lon": "-66", "elev": "10"}, "número"),
             ({"lat": "10", "lon": "-66"}, "elevación")]
    for params, palabra in casos:
        LOG.clear()
        h = c.get("/ra/cercanos", query_string=params).get_data(as_text=True)
        assert palabra in h and 'role="alert"' in h, (params, palabra)
        assert not [x for x in sqls() if "anclaje_de_ra" in x], f"consultó con entrada inválida: {params}"


@prueba("F-05: orden/tamaño inválidos y texto malicioso no llegan al SQL")
def _():
    c, _t = cliente()
    ataque = "x'; DROP TABLE hito;--"
    r = c.get("/ra/cercanos", query_string=dict(ORIGEN, orden=ataque, dir="desc;--", tamano="9999"))
    assert r.status_code == 200
    sql, binds = buscar("FETCH NEXT")
    assert "DROP" not in sql and "x'" not in sql and "ORDER BY distancia ASC" in sql and binds["cuantas"] == 10
    r = c.get("/ra/cercanos", query_string=dict(ORIGEN, lat="1; DROP TABLE hito"))
    assert r.status_code == 200 and "DROP" not in " ".join(sqls())


@prueba("F-05: JSON del visor (estructura, 400 sin origen, límite de filas)")
def _():
    c, _t = cliente()
    r = c.get("/ra/cercanos.json", query_string=ORIGEN)
    d = r.get_json()
    x = d["resultados"][0]
    assert r.status_code == 200 and d["origen"]["elev"] == 920.0
    assert x["recurso_3d"] == "modelo_plaza" and x["radio_activacion_m"] == 50 and x["anclaje"]["azimut"] == 45
    assert "/hito?e=" in x["ficha"] and buscar("FETCH FIRST")[1]["limite"] == 200
    assert c.get("/ra/cercanos.json").status_code == 400
    assert c.get("/ra/cercanos.json", query_string={"lat": "99", "lon": "1", "elev": "1"}).status_code == 400


@prueba("F-05: error de Oracle -> mensaje amigable, sin traza")
def _():
    c, _t = cliente()
    FALLAR["anclaje_de_ra"] = error_oracle(942, "ORA-00942: table or view does not exist")
    r = c.get("/ra/cercanos", query_string=ORIGEN)
    assert r.status_code == 500 and "traceback" not in r.get_data(as_text=True).lower()


@prueba("F-05: la fórmula SQL de distancia coincide con la referencia (SQLite como calculadora)")
def _():
    import math
    import sqlite3
    con = sqlite3.connect(":memory:")
    puntos = [((10.5061, -66.9146), (10.5062, -66.9147)), ((10.5061, -66.9146), (8.5897, -71.1561)),
              ((10.5061, -66.9146), (10.5061, -66.9146)), ((0.0, 0.0), (0.0, 179.9999)),
              ((-34.6, -58.4), (10.5, -66.9))]
    for (la1, lo1), (la2, lo2) in puntos:
        expr = consultas._haversine(la1, lo1, la2, lo2).replace("LEAST(", "min(").replace("POWER(", "pow(")
        sql_val = con.execute("SELECT " + expr).fetchone()[0]
        f1, f2 = math.radians(la1), math.radians(la2)
        a = math.sin((f2 - f1) / 2) ** 2 + math.cos(f1) * math.cos(f2) * math.sin(math.radians(lo2 - lo1) / 2) ** 2
        ref = 2 * consultas.RADIO_TERRESTRE_M * math.asin(min(1, math.sqrt(a)))
        assert abs(sql_val - ref) < 1e-6, (la1, lo1, la2, lo2, sql_val, ref)
    # Verificación independiente (aproximación plana): raíz(1,9164² + (4,2415·cos 9,55°)²) · 111,19 km/° ≈ 511,6 km
    expr = consultas._haversine(10.5061, -66.9146, 8.5897, -71.1561).replace("LEAST(", "min(").replace("POWER(", "pow(")
    km = con.execute("SELECT " + expr).fetchone()[0] / 1000
    assert 509 < km < 514, km


# ------------------------------------------------------------------ CRUD-05 · anclajes
@prueba("CRUD-05: solo la institución gestiona anclajes (visitante y ente son redirigidos)")
def _():
    for rol in ("visitante", "ente"):
        c, t = cliente(rol)
        for ruta, metodo in (("/ra/nuevo", "get"), ("/ra/editar", "get")):
            r = getattr(c, metodo)(ruta, query_string=KA)
            assert r.status_code == 302, (rol, ruta)
        r = c.post("/ra/eliminar", data=dict(KA, csrf=t))
        assert r.status_code == 302
        assert not [x for x, _b in LOG if x.startswith(("INSERT", "UPDATE", "DELETE"))], rol


@prueba("CRUD-05: la institución ve la gestión en el visor y la ficha lista sus anclajes con acciones")
def _():
    c, _t = cliente("institucion")
    h = c.get("/ra/cercanos", query_string=ORIGEN).get_data(as_text=True)
    assert "Gestión de anclajes de realidad aumentada" in h and "Nuevo anclaje" in h
    assert "Editar anclaje" in h and "Eliminar anclaje" in h
    f = c.get("/hito", query_string=K).get_data(as_text=True)
    assert "/ra/editar?" in f and "/ra/eliminar" in f and "/ra/nuevo?" in f
    c2, _t2 = cliente("visitante")
    f2 = c2.get("/hito", query_string=K).get_data(as_text=True)
    assert "/ra/editar?" not in f2 and "/ra/eliminar" not in f2


@prueba("CRUD-05: crear anclaje (INSERT con binds, advertencia geográfica y redirección segura)")
def _():
    c, t = cliente("institucion")
    clave = "~~".join(K[x] for x in ("e", "m", "p", "h"))
    r = c.post("/ra/nuevo", data=dict(DATOS_ANCLAJE, hito=clave, csrf=t, next="/ra/cercanos?lat=1"))
    assert r.status_code == 302 and r.headers["Location"].endswith("/ra/cercanos?lat=1")
    sql, binds = buscar("INSERT INTO anclaje_de_ra")
    assert binds["e"] == K["e"] and binds["h"] == K["h"] and str(binds["escala"]) == "1.0"
    assert binds["identificador_recurso_3d"] == "modelo_plaza_bolivar"
    r = c.post("/ra/nuevo", data=dict(DATOS_ANCLAJE, hito=clave, csrf=t, next="//evil.com"))
    assert "evil.com" not in r.headers["Location"], "redirección abierta"


@prueba("CRUD-05: crear anclaje sin hito o con número inválido muestra error y conserva lo escrito")
def _():
    c, t = cliente("institucion")
    h = c.post("/ra/nuevo", data=dict(DATOS_ANCLAJE, hito="", csrf=t)).get_data(as_text=True)
    assert "Seleccione el hito" in h and 'value="modelo_plaza_bolivar"' in h
    clave = "~~".join(K[x] for x in ("e", "m", "p", "h"))
    h = c.post("/ra/nuevo", data=dict(DATOS_ANCLAJE, hito=clave, csrf=t, azimut="abc")).get_data(as_text=True)
    assert "azimut" in h and not [x for x, _b in LOG if x.startswith("INSERT")]
    # un valor fuera de rango lo rechaza la base (RR-06) y se traduce
    FALLAR["INSERT INTO anclaje_de_ra"] = error_oracle(
        2290, "ORA-02290: check constraint (RUTAS.CK_ANCLAJE_ANGULOS) violated")
    h = c.post("/ra/nuevo", data=dict(DATOS_ANCLAJE, hito=clave, csrf=t, azimut="400")).get_data(as_text=True)
    assert "RR-06" in h


@prueba("CRUD-05: editar anclaje identifica la fila por su clave anterior (hito + lat + lon + altitud)")
def _():
    c, t = cliente("institucion")
    h = c.get("/ra/editar", query_string=KA).get_data(as_text=True)
    assert 'name="azimut"' in h and 'value="asset://plaza"' in h
    r = c.post("/ra/editar", data=dict(KA, **dict(DATOS_ANCLAJE, latitud="10.5070"), csrf=t))
    assert r.status_code == 302
    sql, binds = buscar("UPDATE anclaje_de_ra")
    assert "latitud = :lat AND longitud = :lon AND altitud_sobre_suelo = :alt" in sql
    assert str(binds["lat"]) == "10.5062" and str(binds["n_latitud"]) == "10.5070"
    assert c.get("/ra/editar", query_string=K).status_code == 404, "sin clave del anclaje"


@prueba("CRUD-05: eliminar anclaje exige CSRF y borra solo la fila identificada")
def _():
    c, t = cliente("institucion")
    assert c.post("/ra/eliminar", data=KA).status_code == 400, "sin CSRF"
    r = c.post("/ra/eliminar", data=dict(KA, csrf=t))
    assert r.status_code == 302
    sql, binds = buscar("DELETE FROM anclaje_de_ra")
    assert "altitud_sobre_suelo = :alt" in sql and str(binds["alt"]) == "1.5"


@prueba("CRUD-01: el evento se identifica por hito, nombre y fecha de inicio (Entrega 1)")
def _():
    c, t = cliente("institucion")
    c.post("/hito/accion/evento-eliminar", data=dict(K, csrf=t, nombre_evento="Feria", fecha_inicio="2027-01-05"))
    sql, binds = buscar("DELETE FROM evento")
    assert "fecha_inicio = :ini" in sql and str(binds["ini"]) == "2027-01-05"
    h = c.get("/hito", query_string=K).get_data(as_text=True)
    assert 'name="fecha_inicio" value="2027-12-20"' in h or 'name="fecha_inicio" value="2026-12-20"' in h


# ------------------------------------------------------------------ F-08 · observatorio territorial y CRUD-08
def _con_with():
    return [(x, b) for x, b in LOG if x.lstrip().startswith("WITH hitos_t")]


@prueba("F-08: el observatorio lo consultan administrador, institución y ente; el visitante es redirigido")
def _():
    c, _t = cliente("visitante")
    assert c.get("/observatorio", query_string={"estado": "Mérida"}).status_code == 302
    assert not _con_with(), "el visitante no debe ejecutar el observatorio"
    for rol in ("administrador", "institucion", "ente"):
        c, _t = cliente(rol)
        r = c.get("/observatorio", query_string={"estado": "Mérida"})
        assert r.status_code == 200, rol


@prueba("F-08: sin estado no consulta nada y pide elegirlo")
def _():
    c, _t = cliente("ente")
    h = c.get("/observatorio").get_data(as_text=True)
    assert "Elija un estado para ver el observatorio" in h and not _con_with()


@prueba("F-08: M-08 muestra cuatro indicadores y tres tablas con los datos de RC-08")
def _():
    c, _t = cliente("ente")
    h = c.get("/observatorio", query_string={"estado": "Mérida", "municipio": "Libertador"}).get_data(as_text=True)
    for rotulo in ("Hitos registrados", "Rutas con origen en el territorio", "Incidencias activas",
                   "Rutas afectadas por incidencias en sus hitos, vías o tramos"):
        assert rotulo in h, rotulo
    assert h.count('<div class="indicador') == 4
    for titulo in ("Hitos por categoría y estado operativo", "Brechas de oferta", "Incidencias activas por severidad"):
        assert titulo in h, titulo
    assert "Clausurado temporalmente" in h and "Cerrado permanentemente" in h and "En restauración" in h
    assert "Sin hitos ni rutas" in h and "Sin rutas" in h, "brechas rotuladas (sin el relleno de Oracle)"
    # por incidencia: elemento afectado, severidad, institución custodia (solo hitos) y rutas afectadas
    assert "Institución X" in h and "No aplica (no es un hito)" in h and "Sin custodia registrada" in h
    assert "Ninguna ruta lo usa" in h and "Casco Histórico (Libertador)" in h
    assert h.index(">crítica<") < h.index(">media<") < h.index(">baja<"), "orden por severidad"
    assert "Detalle de hitos e institución responsable" in h
    assert "Territorio: <strong>Mérida › Libertador</strong>" in h


@prueba("F-08: el texto de la base se escapa en el HTML (nada de etiquetas inyectadas)")
def _():
    c, _t = cliente("institucion")
    h = c.get("/observatorio", query_string={"estado": "Mérida"}).get_data(as_text=True)
    for crudo in ("<b>Oeste</b>", "<i>", "<u>Bolívar</u>"):
        assert crudo not in h, crudo
    assert "&lt;b&gt;Oeste&lt;/b&gt;" in h


@prueba("F-08: variables enlazadas solo las que usa cada consulta; el texto del usuario no entra al SQL")
def _():
    c, _t = cliente("ente")
    ataque = "x'; DROP TABLE hito;--"
    c.get("/observatorio", query_string={"estado": "Mérida", "municipio": "Libertador", "parroquia": "Milla",
                                         "categoria": "Plaza"})
    consultas_f08 = _con_with()
    assert len(consultas_f08) == 5, "cinco consultas: indicadores, categorías, brechas, incidencias y hitos"
    for sql, binds in consultas_f08:
        usadas = set(re.findall(r":([a-z_]+)", sql))
        assert set(binds) == usadas, (set(binds) ^ usadas)
    LOG.clear()
    c.get("/observatorio", query_string={"estado": ataque, "municipio": ataque, "categoria": ataque})
    assert not _con_with(), "un estado inexistente no consulta"
    c.get("/observatorio", query_string={"estado": "Mérida", "categoria": ataque})
    for sql in sqls():
        assert "DROP" not in sql and ataque not in sql


@prueba("F-08: una parroquia sin municipio, o un municipio ajeno al estado, se descarta con aviso")
def _():
    c, _t = cliente("ente")
    h = c.get("/observatorio", query_string={"estado": "Mérida", "parroquia": "Milla"}).get_data(as_text=True)
    sql, binds = _con_with()[0]
    assert binds["municipio"] is None and binds["parroquia"] is None
    h = c.get("/observatorio", query_string={"estado": "Mérida", "municipio": "Inventado"}).get_data(as_text=True)
    assert "no pertenece a ese estado" in h
    h = c.get("/observatorio", query_string={"estado": "Mérida", "municipio": "Libertador",
                                             "parroquia": "Inventada"}).get_data(as_text=True)
    assert "no pertenece a ese municipio" in h


@prueba("F-08: solo el administrador ve las acciones de gestión del territorio y de las categorías")
def _():
    c, _t = cliente("administrador")
    h = c.get("/observatorio", query_string={"estado": "Mérida"}).get_data(as_text=True)
    assert "Gestionar territorio" in h and "Gestionar categorías" in h
    for rol in ("institucion", "ente"):
        c, _t = cliente(rol)
        h = c.get("/observatorio", query_string={"estado": "Mérida"}).get_data(as_text=True)
        assert "Gestionar territorio" not in h and "Gestionar categorías" not in h, rol
        assert c.get("/observatorio/territorio").status_code == 302
        assert c.get("/observatorio/categorias").status_code == 302


@prueba("CRUD-08: el administrador ve estados, municipios y parroquias; eliminar siempre se ofrece, renombrar solo sin dependientes")
def _():
    c, _t = cliente("administrador")
    DEPENDIENTES["municipio"] = 3                       # el primer estado tiene municipios
    h = c.get("/observatorio/territorio", query_string={"estado": "Distrito Capital", "municipio": "Libertador"}
              ).get_data(as_text=True)
    assert "Estados" in h and "Municipios de Distrito Capital" in h and "Parroquias de Libertador" in h
    assert "3 municipios" in h and "Sin cambio de nombre" in h, "con dependientes no se renombra el territorio"
    assert h.count("/observatorio/catalogo/eliminar") >= 3, "Eliminar se ofrece siempre: lo rechaza el SGBD"
    assert "Sin dependientes" in h and "/observatorio/catalogo/eliminar" in h and "/observatorio/catalogo/renombrar" in h
    assert "&lt;b&gt;" in h and "<b>" not in h, "nombres escapados"
    h2 = c.get("/observatorio/territorio", query_string={"estado": "Inexistente"}).get_data(as_text=True)
    assert "El estado indicado no existe" in h2 and "Municipios de" not in h2


@prueba("CRUD-08: solo el administrador modifica catálogos (los demás roles son redirigidos, sin escribir)")
def _():
    for rol in ("visitante", "institucion", "ente"):
        c, t = cliente(rol)
        for accion in ("crear", "renombrar", "eliminar"):
            r = c.post(f"/observatorio/catalogo/{accion}", data=dict(csrf=t, nivel="categoria", nombre="X",
                                                                      nuevo="Y", actual="X"))
            assert r.status_code == 302, (rol, accion)
        assert not [x for x, _b in LOG if x.startswith(("INSERT", "UPDATE", "DELETE"))], rol


@prueba("CRUD-08: crear exige CSRF; nivel o acción desconocidos se rechazan")
def _():
    c, t = cliente("administrador")
    assert c.post("/observatorio/catalogo/crear", data=dict(nivel="categoria", nombre="X")).status_code == 400
    assert c.post("/observatorio/catalogo/crear", data=dict(csrf=t, nivel="hito; DROP", nombre="X")).status_code == 400
    assert c.post("/observatorio/catalogo/inventada", data=dict(csrf=t, nivel="categoria")).status_code == 404
    assert not [x for x, _b in LOG if x.startswith(("INSERT", "UPDATE", "DELETE"))]


@prueba("CRUD-08: crear categoría y territorio (INSERT con binds; duplicado se detecta sin distinguir tildes ni mayúsculas)")
def _():
    c, t = cliente("administrador")
    r = c.post("/observatorio/catalogo/crear", data=dict(csrf=t, nivel="categoria", nombre="  Fortín   colonial ",
                                                          next="/observatorio/categorias"), follow_redirects=True)
    h = r.get_data(as_text=True)
    assert "Se creó la categoría «Fortín colonial»" in h
    sql, binds = buscar("INSERT INTO categoria")
    assert binds["nuevo"] == "Fortín colonial" and binds["norm"] == "FORTIN COLONIAL"
    assert "NOT EXISTS" in sql and "Fortín" not in sql
    c.post("/observatorio/catalogo/crear", data=dict(csrf=t, nivel="municipio", nombre="Sucre", p0="Mérida"))
    sql, binds = buscar("INSERT INTO municipio")
    assert binds["c0"] == "Mérida" and binds["nuevo"] == "Sucre" and "t.nombre_estado = :c0" in sql
    c.post("/observatorio/catalogo/crear", data=dict(csrf=t, nivel="parroquia", nombre="San José", p0="Mérida", p1="Sucre"))
    sql, binds = buscar("INSERT INTO parroquia")
    assert (binds["c0"], binds["c1"], binds["norm"]) == ("Mérida", "Sucre", "SAN JOSE")
    FILAS["INSERT INTO estado"] = 0                      # la base informa que ya existía uno equivalente
    h = c.post("/observatorio/catalogo/crear", data=dict(csrf=t, nivel="estado", nombre="MÉRIDA"),
               follow_redirects=True).get_data(as_text=True)
    assert "Ya existe el estado con un nombre equivalente" in h


@prueba("CRUD-08: nombres vacíos, con separadores, con caracteres de control o demasiado largos se rechazan sin escribir")
def _():
    c, t = cliente("administrador")
    casos = {"": "Indique", "   ": "Indique", "Plaza|Museo": "no puede contener", "a~~b": "no puede contener",
             "<script>": "no puede contener", "x\x07y": "no puede contener",
             "Ñ" * 31: "demasiado largo"}                # 31 letras con tilde ocupan 62 bytes > 60
    for nombre, esperado in casos.items():
        LOG.clear()
        h = c.post("/observatorio/catalogo/crear", data=dict(csrf=t, nivel="categoria", nombre=nombre),
                   follow_redirects=True).get_data(as_text=True)
        assert esperado in h, (nombre, esperado)
        assert not [x for x, _b in LOG if x.startswith("INSERT")], nombre
    LOG.clear()
    c.post("/observatorio/catalogo/crear", data=dict(csrf=t, nivel="parroquia", nombre="X", p0="Mérida"))   # falta p1
    assert not [x for x, _b in LOG if x.startswith("INSERT")], "falta el municipio superior"


@prueba("CRUD-08: renombrar una categoría usa PKG_CATEGORIA (también con dependientes); el territorio solo sin dependientes")
def _():
    c, t = cliente("administrador")
    datos = dict(csrf=t, nivel="categoria", actual="Museo", nuevo="Museo de arte")
    DEPENDIENTES["clasifica"] = 4                         # con hitos clasificados: igual se renombra
    h = c.post("/observatorio/catalogo/renombrar", data=datos, follow_redirects=True).get_data(as_text=True)
    assert "Se cambió el nombre de la categoría «Museo» a «Museo de arte»" in h
    sql, binds = buscar("pkg_categoria.renombrar")
    assert binds == {"actual": "Museo", "nuevo": "Museo de arte"}
    assert not [x for x, _b in LOG if x.startswith("UPDATE categoria")], "no hay UPDATE directo de la clave"
    # reglas del paquete (nombre equivalente, inexistente): ORA-20001 se muestra como regla, sin traza
    LOG.clear(); DEPENDIENTES.clear()
    FALLAR["pkg_categoria.renombrar"] = error_oracle(
        20001, "ORA-20001: Ya existe una categoría con un nombre equivalente a «museo».\nORA-06512: at line 1")
    h = c.post("/observatorio/catalogo/renombrar", data=datos, follow_redirects=True).get_data(as_text=True)
    assert "Ya existe una categoría con un nombre equivalente a «museo»" in h and "ORA-06512" not in h
    FALLAR.clear(); LOG.clear()
    # territorio: sigue sin renombrarse cuando hay dependientes
    DEPENDIENTES["municipio"] = 3
    d2 = dict(csrf=t, nivel="estado", actual="Mérida", nuevo="Mérida 2")
    h = c.post("/observatorio/catalogo/renombrar", data=d2, follow_redirects=True).get_data(as_text=True)
    assert "No se puede cambiar el nombre: el registro tiene 3 municipios" in h
    assert not [x for x, _b in LOG if x.startswith("UPDATE")], "con dependientes no se actualiza el territorio"
    DEPENDIENTES.clear()
    h = c.post("/observatorio/catalogo/renombrar", data=d2, follow_redirects=True).get_data(as_text=True)
    assert "Se cambió el nombre del estado «Mérida» a «Mérida 2»" in h
    sql, binds = buscar("UPDATE estado")
    assert binds["nuevo"] == "Mérida 2" and binds["norm"] == "MERIDA 2"
    LOG.clear(); FILAS["UPDATE estado"] = 0
    h = c.post("/observatorio/catalogo/renombrar", data=d2, follow_redirects=True).get_data(as_text=True)
    assert "ya no existe o ya hay otro con un nombre equivalente" in h


@prueba("CRUD-08: eliminar siempre se envía a la base; con dependientes la rechaza la clave foránea (ORA-02292)")
def _():
    c, t = cliente("administrador")
    datos = dict(csrf=t, nivel="parroquia", p0="Mérida", p1="Libertador", actual="Milla")
    h = c.post("/observatorio/catalogo/eliminar", data=datos, follow_redirects=True).get_data(as_text=True)
    assert "Se eliminó la parroquia «Milla»" in h
    sql, binds = buscar("DELETE FROM parroquia")
    assert (binds["c0"], binds["c1"], binds["c2"]) == ("Mérida", "Libertador", "Milla")
    LOG.clear()
    DEPENDIENTES["hito"] = 2                             # la aplicación ya no lo consulta: el DELETE se envía igual
    FALLAR["DELETE FROM parroquia"] = error_oracle(
        2292, "ORA-02292: integrity constraint (RUTAS.FK_HITO_PARROQUIA) violated - child record found")
    h = c.post("/observatorio/catalogo/eliminar", data=datos, follow_redirects=True).get_data(as_text=True)
    assert "tiene hitos registrados" in h and "traza" not in h.lower()


@prueba("CRUD-08: mensajes de las claves foráneas al borrar (desde el punto de vista del registro que se borra)")
def _():
    esperado = {"FK_MUNICIPIO_ESTADO": "tiene municipios", "FK_PARROQUIA_MUNICIPIO": "tiene parroquias",
                "FK_HITO_PARROQUIA": "tiene hitos", "FK_RUTA_MUNICIPIO": "hay rutas con origen",
                "FK_VIA_MUNICIPIO": "tiene vías", "FK_CLASIFICA_CATEGORIA": "hitos clasificados",
                "FK_TEMATIZA_CATEGORIA": "rutas que la usan"}
    for restriccion, frase in esperado.items():
        texto, tipo = errores.mensaje_amigable(error_oracle(
            2292, f"ORA-02292: integrity constraint (RUTAS.{restriccion}) violated - child record found"))
        assert frase in texto and tipo == "regla", restriccion
    # el mismo nombre al INSERTAR (ORA-02291) mantiene su mensaje de «no existe»
    texto, _tipo = errores.mensaje_amigable(error_oracle(
        2291, "ORA-02291: integrity constraint (RUTAS.FK_PARROQUIA_MUNICIPIO) violated - parent key not found"))
    assert "municipio indicado no existe" in texto
    texto, _tipo = errores.mensaje_amigable(error_oracle(
        2291, "ORA-02291: integrity constraint (RUTAS.FK_HITO_PARROQUIA) violated - parent key not found"))
    assert "no forman un territorio válido" in texto
    texto, _tipo = errores.mensaje_amigable(error_oracle(12899, "ORA-12899: value too large for column"))
    assert "demasiado largo" in texto
    texto, _tipo = errores.mensaje_amigable(error_oracle(1, "ORA-00001: unique constraint (RUTAS.PK_ESTADO) violated"))
    assert "Ya existe un estado" in texto


@prueba("CRUD-08: la redirección tras una acción solo acepta rutas internas")
def _():
    c, t = cliente("administrador")
    r = c.post("/observatorio/catalogo/crear", data=dict(csrf=t, nivel="categoria", nombre="X", next="//evil.com"))
    assert r.status_code == 302 and "evil.com" not in r.headers["Location"]
    r = c.post("/observatorio/catalogo/crear", data=dict(csrf=t, nivel="categoria", nombre="X",
                                                          next="/observatorio/categorias"))
    assert r.headers["Location"].endswith("/observatorio/categorias")


@prueba("CRUD-08: el SQL de gestión sale de listas fijas (ningún texto del usuario forma parte de la sentencia)")
def _():
    c, t = cliente("administrador")
    raro = "Zulia'); DROP TABLE estado;--"
    c.get("/observatorio/territorio", query_string={"estado": raro, "municipio": raro})
    c.post("/observatorio/catalogo/crear", data=dict(csrf=t, nivel="estado", nombre=raro))
    c.post("/observatorio/catalogo/renombrar", data=dict(csrf=t, nivel="estado", actual=raro, nuevo="Otro"))
    c.post("/observatorio/catalogo/eliminar", data=dict(csrf=t, nivel="estado", actual=raro))
    assert any(x.startswith("DELETE") for x in sqls()), "debe haber ejecutado el borrado"
    for sql in sqls():
        assert "DROP" not in sql and "Zulia" not in sql, sql[:80]


@prueba("CRUD-08: redacción correcta: «del estado» y singular con un solo dependiente")
def _():
    c, t = cliente("administrador")
    h = c.post("/observatorio/catalogo/renombrar", data=dict(csrf=t, nivel="estado", actual="X", nuevo="Y"),
               follow_redirects=True).get_data(as_text=True)
    assert "Se cambió el nombre del estado «X» a «Y»" in h and "de el estado" not in h
    assert consultas._etiqueta_dep("rutas que la usan como temática", 1) == "ruta que la usa como temática"
    assert consultas._etiqueta_dep("rutas que la usan como temática", 2) == "rutas que la usan como temática"
    assert consultas._etiqueta_dep("hitos clasificados con ella", 1) == "hito clasificado con ella"
    assert consultas._etiqueta_dep("vías", 0) == "vías"


@prueba("F-08: el administrador es un actor más: cuenta app_administrador y acceso a la auditoría")
def _():
    import config
    assert config.CUENTAS["administrador"] == "app_administrador"
    assert config.ETIQUETAS_ROL["administrador"] == "Administrador de la plataforma"
    c, _t = cliente("administrador")
    assert c.get("/auditoria").status_code == 200
    h = c.get("/hitos").get_data(as_text=True)
    assert "Administrador de la plataforma" in h and ">Observatorio<" in h
    assert "Registrar hito" not in h, "el administrador no gestiona hitos"
    assert c.get("/ra/nuevo").status_code == 302, "ni anclajes de RA"
    c2, _t2 = cliente("visitante")
    assert ">Observatorio<" not in c2.get("/hitos").get_data(as_text=True)


@prueba("F-08: sintaxis Oracle de todas las sentencias del observatorio y de la gestión (sqlglot)")
def _():
    try:
        import sqlglot
    except ImportError:
        resultados.append((True, "  (omitida: sqlglot no instalado)"))
        return
    c, t = cliente("administrador")
    for filtros in ({"estado": "Mérida"}, {"estado": "Mérida", "municipio": "Libertador"},
                    {"estado": "Mérida", "municipio": "Libertador", "parroquia": "Milla", "categoria": "Plaza"}):
        c.get("/observatorio", query_string=filtros)
    for nivel, extra in (("estado", {}), ("municipio", {"p0": "Mérida"}), ("parroquia", {"p0": "Mérida", "p1": "Libertador"}),
                         ("categoria", {})):
        base = dict(csrf=t, nivel=nivel, **extra)
        c.post("/observatorio/catalogo/crear", data=dict(base, nombre="Nuevo"))
        c.post("/observatorio/catalogo/renombrar", data=dict(base, actual="Uno", nuevo="Dos"))
        c.post("/observatorio/catalogo/eliminar", data=dict(base, actual="Uno"))
    c.get("/observatorio/territorio", query_string={"estado": "Distrito Capital", "municipio": "Libertador"})
    c.get("/observatorio/categorias")
    revisadas = 0
    for sql in set(sqls()):
        if sql.lstrip().upper().startswith("BEGIN"):      # llamadas a paquetes (PL/SQL): no son sentencias SQL sueltas
            continue
        sqlglot.parse_one(sql, read="oracle")
        revisadas += 1
    assert revisadas >= 20, f"solo {revisadas} sentencias revisadas"



# ------------------------------------------------------------------ sintaxis SQL (sqlglot, si está instalado)
# ------------------------------------------------------------------ F-04 · evaluaciones de una ruta
def config_tamanos():
    import config
    return config.TAMANOS_PAGINA


DATOS_EVAL = dict(objeto="501", tipo_documento="cédula", numero_documento="V-28456123",
                  calificacion="5", seguridad="4", opinion="Excelente recorrido")


@prueba("F-04: sin ruta elegida muestra el tablero de calidad y destaca la ruta de baja valoración")
def _():
    c, _t = cliente("visitante")
    r = c.get("/evaluaciones")
    t = r.get_data(as_text=True)
    assert r.status_code == 200
    assert "Casco Histórico" in t and "baja valoración" in t
    assert t.count("baja valoración") == 1, "solo la ruta con promedio < 3 debe destacarse (y no la que no tiene evaluaciones)"
    assert "Ruta Centro &lt;Accesible&gt;" in t, "el nombre de la ruta debe escaparse"
    assert "Publicar evaluación" not in t, "sin ruta elegida no hay formulario"


@prueba("F-04 · RC-04/M-04: con una ruta muestra los tres indicadores, la tabla y el panel de publicación")
def _():
    c, _t = cliente("visitante")
    r = c.get("/evaluaciones", query_string={"ruta": "501"})
    t = r.get_data(as_text=True)
    assert r.status_code == 200
    for esperado in ("calificación promedio", "seguridad percibida promedio", "evaluaciones verificadas sobre el total",
                     "7 / 14", "Publicar evaluación", "Ver mis evaluaciones", "verificada", "sin verificar"):
        assert esperado in t, esperado
    assert "<script>alert(1)</script>" not in t and "&lt;script&gt;" in t, "la opinión debe escaparse"
    assert "★" in t and 'name="objeto" value="501"' in t


@prueba("F-04: la tabla pagina, ordena con lista blanca y filtra las verificadas")
def _():
    c, _t = cliente("visitante")
    t = c.get("/evaluaciones", query_string={"ruta": "501", "tamano": "10"}).get_data(as_text=True)
    assert "Siguiente" in t and "pagina=2" in t
    c.get("/evaluaciones", query_string={"ruta": "501", "orden": "calificacion", "dir": "asc"})
    assert "ORDER BY e.calificacion ASC" in " ".join(buscar("OFFSET :desde")[0].split())
    c.get("/evaluaciones", query_string={"ruta": "501", "orden": "1; DROP TABLE evaluacion"})
    assert "DROP" not in " ".join(sqls()), "una columna de orden inválida no debe llegar al SQL"
    assert "ORDER BY e.fecha_emision DESC" in " ".join(buscar("OFFSET :desde")[0].split())
    c.get("/evaluaciones", query_string={"ruta": "501", "verificadas": "1"})
    assert "e.marca_verificacion = 1" in buscar("OFFSET :desde")[0]


@prueba("F-04: el visitante se muestra con primer nombre e inicial; nunca su documento")
def _():
    c, _t = cliente("institucion")
    t = c.get("/evaluaciones", query_string={"ruta": "501"}).get_data(as_text=True)
    assert "Visitante1 A." in t
    sql = " ".join(buscar("OFFSET :desde")[0].split())
    assert "SUBSTR(v.nombres" in sql and "e.numero_documento," not in sql.split("FROM")[0]
    assert "V-28456123" not in t
    assert "Publicar evaluación" not in t, "la institución solo lee: no ve el formulario"


@prueba("F-04: una ruta inexistente avisa y vuelve al tablero")
def _():
    c, _t = cliente("visitante")
    r = c.get("/evaluaciones", query_string={"ruta": "999"})
    t = r.get_data(as_text=True)
    assert r.status_code == 200 and "La ruta indicada no existe" in t and "Calidad de las rutas" in t


@prueba("F-04: roles: visitante, institución y ente leen; el administrador no entra a /evaluaciones")
def _():
    for rol, esperado in (("visitante", 200), ("institucion", 200), ("ente", 200), ("administrador", 302)):
        c, _t = cliente(rol)
        assert c.get("/evaluaciones").status_code == esperado, rol
    c, _t = cliente("administrador")
    assert 'href="/evaluaciones"' not in c.get("/observatorio").get_data(as_text=True)
    c, _t = cliente("visitante")
    assert 'href="/evaluaciones"' in c.get("/hitos").get_data(as_text=True)


@prueba("CRUD-04: publicar crea con INSERT y NO envía la marca de verificación (la deriva el trigger, RR-09)")
def _():
    CREADA["marca"] = 1
    c, token = cliente("visitante")
    r = c.post("/evaluaciones/publicar", data=dict(DATOS_EVAL, csrf=token, next="/evaluaciones?ruta=501"),
               follow_redirects=True)
    t = r.get_data(as_text=True)
    assert "RES-0049 publicada con la marca de recorrido verificado" in t
    sql, binds = buscar("INSERT INTO evaluacion")
    assert binds == dict(opinion="Excelente recorrido", calificacion=5, seguridad=4, tipo="cédula",
                         numero="V-28456123", id_objeto=501)
    assert ":marca" not in sql and ", 0, :calificacion" in " ".join(sql.split()), "la marca va fija en 0 y el trigger la reemplaza"
    assert "SYSDATE" in sql, "la fecha de emisión la fija el servidor"


@prueba("CRUD-04: si la evaluación queda sin verificar, el mensaje lo explica")
def _():
    CREADA["marca"] = 0
    c, token = cliente("visitante")
    t = c.post("/evaluaciones/publicar", data=dict(DATOS_EVAL, csrf=token), follow_redirects=True).get_data(as_text=True)
    assert "Quedó sin verificar" in t
    CREADA["marca"] = 1


@prueba("CRUD-04 · RR-08: si Oracle rechaza por falta de recorrido, el usuario recibe la regla y nada se guarda")
def _():
    FALLAR["INSERT INTO evaluacion"] = error_oracle(
        20008, "ORA-20008: RR-08: solo puede evaluar quien completó un recorrido de la ruta o registró su paso por el lugar.\nORA-06512: en \"RUTAS.TRG_EVALUACION_RR08_RR09\", línea 8")
    c, token = cliente("visitante")
    t = c.post("/evaluaciones/publicar", data=dict(DATOS_EVAL, csrf=token), follow_redirects=True).get_data(as_text=True)
    assert "RR-08" in t and "ORA-" not in t.split("RR-08")[0][-200:] or "RR-08" in t
    assert "ORA-06512" not in t, "no debe mostrarse la traza de Oracle"
    assert "RES-0049" not in t


@prueba("CRUD-04: validación de forma antes de llegar a la base")
def _():
    c, token = cliente("visitante")
    casos = [(dict(DATOS_EVAL, calificacion="6"), "de 1 a 5"), (dict(DATOS_EVAL, calificacion=""), "calificación"),
             (dict(DATOS_EVAL, seguridad="0"), "de 1 a 5"), (dict(DATOS_EVAL, opinion="   "), "opinión"),
             (dict(DATOS_EVAL, opinion="x" * 1001), "1000"), (dict(DATOS_EVAL, objeto="abc"), "ruta o el hito")]
    for datos, texto in casos:
        LOG.clear()
        t = c.post("/evaluaciones/publicar", data=dict(datos, csrf=token), follow_redirects=True).get_data(as_text=True)
        assert texto in t, (datos, texto)
        assert not [s for s in sqls() if "INSERT" in s], f"no debe insertar: {datos}"


@prueba("CRUD-04: un documento que no corresponde a un visitante registrado se informa sin insertar")
def _():
    VISITANTE_EXISTE["si"] = False
    try:
        c, token = cliente("visitante")
        t = c.post("/evaluaciones/publicar", data=dict(DATOS_EVAL, csrf=token), follow_redirects=True).get_data(as_text=True)
        assert "no corresponde a un visitante registrado" in t
        assert not [s for s in sqls() if "INSERT" in s]
    finally:
        VISITANTE_EXISTE["si"] = True


@prueba("CRUD-04: sin CSRF no se publica; institución y ente no pueden publicar; no existen editar ni eliminar")
def _():
    c, token = cliente("visitante")
    assert c.post("/evaluaciones/publicar", data=DATOS_EVAL).status_code == 400
    for rol in ("institucion", "ente", "administrador"):
        c, token = cliente(rol)
        LOG.clear()
        assert c.post("/evaluaciones/publicar", data=dict(DATOS_EVAL, csrf=token)).status_code == 302, rol
        assert not [x for x in sqls() if "INSERT" in x], f"{rol} no debe llegar a insertar"
    reglas = {r.rule for r in app.url_map.iter_rules()}
    assert not [r for r in reglas if r.startswith("/evaluaciones") and any(x in r for x in ("editar", "eliminar", "borrar"))]
    assert "UPDATE evaluacion" not in open(Path(consultas.__file__), encoding="utf-8").read()
    assert "DELETE FROM evaluacion" not in open(Path(consultas.__file__), encoding="utf-8").read()


@prueba("F-04: «mis evaluaciones» consulta por documento y muestra ruta y hito con su marca")
def _():
    c, _t = cliente("visitante")
    t = c.get("/evaluaciones/mias", query_string={"tipo_documento": "cédula", "numero_documento": "V-28456123"}).get_data(as_text=True)
    assert "Ana María Pérez" in t and "Casco Histórico" in t and "Plaza Bolívar" in t
    assert "verificada" in t and "sin verificar" in t and "Mi opinión &lt;b&gt;x&lt;/b&gt;" in t
    sql, binds = buscar("LEFT JOIN ruta r")
    assert binds == dict(tipo="cédula", numero="V-28456123")
    c2, _t2 = cliente("visitante", documento=False)     # cuenta sin visitante asociado: no consulta nada
    t0 = c2.get("/evaluaciones/mias").get_data(as_text=True)
    assert "no está asociada a un visitante registrado" in t0 and "Ana María" not in t0


@prueba("F-04: «mis evaluaciones» con un documento desconocido lo informa; institución no accede")
def _():
    VISITANTE_EXISTE["si"] = False
    try:
        c, _t = cliente("visitante")
        t = c.get("/evaluaciones/mias").get_data(as_text=True)
        assert "no corresponde a un visitante registrado" in t
    finally:
        VISITANTE_EXISTE["si"] = True
    c, _t = cliente("institucion")
    assert c.get("/evaluaciones/mias").status_code == 302


@prueba("Identidad (F-04): el documento sale SOLO de la sesión; el formulario no puede suplantar a otra persona")
def _():
    CREADA["marca"] = 1
    c, token = cliente("visitante")
    # el formulario intenta publicar a nombre de OTRO documento
    c.post("/evaluaciones/publicar", data=dict(DATOS_EVAL, tipo_documento="pasaporte", numero_documento="P-89451230", csrf=token))
    sql, binds = buscar("INSERT INTO evaluacion")
    assert (binds["tipo"], binds["numero"]) == DOC_SESION, "se usó un documento ajeno enviado por el formulario"
    # «mis evaluaciones» ignora el documento de la dirección y consulta el de la cuenta
    c, _t = cliente("visitante")
    c.get("/evaluaciones/mias", query_string={"tipo_documento": "pasaporte", "numero_documento": "P-89451230"})
    sql, binds = buscar("LEFT JOIN ruta r")
    assert binds == dict(tipo=DOC_SESION[0], numero=DOC_SESION[1]), "consultó el documento de otra persona"
    # los formularios ya no piden documento: solo lo muestran
    t = c.get("/evaluaciones", query_string={"ruta": "501"}).get_data(as_text=True)
    assert 'name="numero_documento"' not in t and "Publica como" in t and "V-28456123" in t


@prueba("Identidad (F-04): una cuenta de visitante sin documento asociado no puede publicar")
def _():
    c, token = cliente("visitante", documento=False)
    t = c.post("/evaluaciones/publicar", data=dict(DATOS_EVAL, csrf=token), follow_redirects=True).get_data(as_text=True)
    assert "no está asociada a un visitante registrado" in t
    assert not [s for s in sqls() if s.lstrip().upper().startswith("INSERT INTO EVALUACION")]


@prueba("F-04: el SQL de evaluaciones usa variables de enlace y la columna de orden sale de una lista fija")
def _():
    c, token = cliente("visitante")
    c.get("/evaluaciones", query_string={"ruta": "501' OR 1=1 --", "orden": "x"})
    c.get("/evaluaciones", query_string={"ruta": "501", "pagina": "-5", "tamano": "9999"})
    c.post("/evaluaciones/publicar", data=dict(DATOS_EVAL, opinion="'; DROP TABLE evaluacion; --", csrf=token))
    for sql in sqls():
        assert "DROP" not in sql and "OR 1=1" not in sql
    sql, binds = buscar("INSERT INTO evaluacion")
    assert binds["opinion"] == "'; DROP TABLE evaluacion; --"
    sql, binds = buscar("OFFSET :desde")
    assert binds["desde"] >= 0 and binds["cuantas"] in config_tamanos()



@prueba("Sintaxis SQL de todas las consultas ejecutadas (sqlglot, dialecto Oracle)")
def _():
    try:
        import sqlglot
    except ImportError:
        resultados.append((True, "  (omitida: sqlglot no instalado)"))
        return
    # Ejecuta los caminos que generan SQL y revisa lo capturado.
    LOG.clear()
    cv, tv = cliente("visitante")                       # F-04 (se crea primero: cliente() limpia el registro)
    c, token = cliente("institucion")
    c.get("/hitos", query_string={"q": "a", "estado": "x", "categoria": "y", "estado_op": "disponible",
                                  "acceso": "1", "proximos": "1", "orden": "calificacion", "dir": "desc"})
    c.get("/hito", query_string=K)
    for accion, extra in (("estado", {"estado_operativo": "disponible"}),
                          ("coordenadas", {"latitud": "1", "longitud": "2", "elevacion": "3"}),
                          ("evento-crear", {"nombre_evento": "e", "fecha_inicio": "2027-01-01", "fecha_fin": "2027-01-02"}),
                          ("evento-eliminar", {"nombre_evento": "e"})):
        c.post(f"/hito/accion/{accion}", data=dict(K, csrf=token, **extra))
    c.get("/auditoria")
    c.get("/ra/cercanos", query_string={"lat": "10.5", "lon": "-66.9", "elev": "900", "orden": "radio", "dir": "desc"})
    c.get("/ra/cercanos.json", query_string={"lat": "10.5", "lon": "-66.9", "elev": "900"})
    c.get("/ra/editar", query_string=dict(K, lat="10.5", lon="-66.9", alt="1"))
    c.get("/ra/nuevo")
    claveh = "~~".join(K[x] for x in ("e", "m", "p", "h"))
    c.post("/ra/nuevo", data=dict(DATOS_ANCLAJE, hito=claveh, csrf=token))
    c.post("/ra/editar", data=dict(K, lat="10.5", lon="-66.9", alt="1", **DATOS_ANCLAJE, csrf=token))
    c.post("/ra/eliminar", data=dict(K, lat="10.5", lon="-66.9", alt="1", csrf=token))
    cv.get("/evaluaciones", query_string={"ruta": "501", "orden": "calificacion", "dir": "asc", "verificadas": "1"})
    cv.get("/evaluaciones", query_string={"ruta": "501"})
    cv.get("/evaluaciones/mias")
    cv.post("/evaluaciones/publicar", data=dict(DATOS_EVAL, csrf=tv))
    revisadas = 0
    for sql in set(sqls()):
        if sql.lstrip().upper().startswith("BEGIN"):
            continue
        sqlglot.parse_one(sql, read="oracle")
        revisadas += 1
    assert revisadas >= 20, f"solo {revisadas} sentencias revisadas"


# ------------------------------------------------------------------ resumen
fallos = [r for ok, r in resultados if not ok]
for ok, r in resultados:
    print(("OK     " if ok else "FALLO  ") + r)
print(f"\n{len(resultados) - len(fallos)} correctas, {len(fallos)} con fallo.")
sys.exit(1 if fallos else 0)
