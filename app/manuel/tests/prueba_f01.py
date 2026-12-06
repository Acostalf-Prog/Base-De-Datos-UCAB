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


def sim_consultar(rol, sql, binds=None):
    LOG.append((sql, dict(binds or {})))
    for frag, exc in FALLAR.items():
        if frag in sql:
            raise exc
    s = " ".join(sql.split())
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
            LOG.clear(); FALLAR.clear()
            fn()
            resultados.append((True, nombre))
        except Exception as exc:          # noqa: BLE001
            resultados.append((False, f"{nombre}  ->  {type(exc).__name__}: {exc}"))
        return fn
    return deco


def cliente(rol="visitante"):
    c = app.test_client()
    guardado = dict(FALLAR); FALLAR.clear()
    c.get("/hitos")                                    # crea la sesión y el token CSRF
    FALLAR.update(guardado)
    with c.session_transaction() as s:
        s["rol"] = rol
        token = s["csrf"]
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


@prueba("CSRF: un POST sin token se rechaza; con token funciona")
def _():
    c, token = cliente()
    assert c.post("/rol", data={"rol": "institucion"}).status_code == 400
    r = c.post("/rol", data={"rol": "institucion", "csrf": token, "next": "/hitos"})
    assert r.status_code == 302
    assert "Registrar hito" in c.get("/hitos").get_data(as_text=True)


@prueba("Redirección segura: next externo se ignora")
def _():
    c, token = cliente()
    r = c.post("/rol", data={"rol": "ente", "csrf": token, "next": "//malo.example"})
    assert r.headers["Location"].endswith("/hitos")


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
    r = c.post("/hito/accion/evento-eliminar", data=dict(K, csrf=token, nombre_evento="X"), follow_redirects=True)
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


# ------------------------------------------------------------------ sintaxis SQL (sqlglot, si está instalado)
@prueba("Sintaxis SQL de todas las consultas ejecutadas (sqlglot, dialecto Oracle)")
def _():
    try:
        import sqlglot
    except ImportError:
        resultados.append((True, "  (omitida: sqlglot no instalado)"))
        return
    # Ejecuta los caminos que generan SQL y revisa lo capturado.
    LOG.clear()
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
    revisadas = 0
    for sql in set(sqls()):
        if sql.lstrip().upper().startswith("BEGIN"):
            continue
        sqlglot.parse_one(sql, read="oracle")
        revisadas += 1
    assert revisadas >= 15, f"solo {revisadas} sentencias revisadas"


# ------------------------------------------------------------------ resumen
fallos = [r for ok, r in resultados if not ok]
for ok, r in resultados:
    print(("OK     " if ok else "FALLO  ") + r)
print(f"\n{len(resultados) - len(fallos)} correctas, {len(fallos)} con fallo.")
sys.exit(1 if fallos else 0)
