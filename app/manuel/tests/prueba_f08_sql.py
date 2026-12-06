"""
Prueba de la LÓGICA de las consultas del observatorio (F-08) sin Oracle.

Las consultas de `consultas.py` están escritas para Oracle. Aquí se traducen a SQLite con sqlglot y se
ejecutan sobre un escenario pequeño, construido a mano, cuyos resultados se calcularon a mano de forma
independiente (no con las mismas consultas). Así se comprueban los cruces: territorio, rutas con origen,
incidencias activas, elementos afectados (hito, vía o tramo), rutas afectadas y brechas de oferta.

Qué NO comprueba: la sintaxis exacta de Oracle (eso lo revisa sqlglot en prueba_f01.py) ni los
privilegios. Eso lo verifica el script db/manuel/09_manuel_f08_observatorio.sql en Oracle.

    python tests/prueba_f08_sql.py
"""
import re
import sqlite3
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RAIZ))

try:
    import sqlglot
except ImportError:
    print("OMITIDA: sqlglot no está instalado (pip install sqlglot).")
    sys.exit(0)

from bloque1 import consultas as q  # noqa: E402  (importa oracledb; no se conecta)

# ------------------------------------------------------------------ escenario
DDL = """
CREATE TABLE dual (x TEXT); INSERT INTO dual VALUES ('X');
CREATE TABLE categoria (nombre_categoria TEXT);
CREATE TABLE institucion (rif_institucion TEXT, denominacion_oficial TEXT);
CREATE TABLE hito (nombre_estado TEXT, nombre_municipio TEXT, nombre_parroquia TEXT, nombre_hito TEXT,
                   estado_operativo TEXT, id_elemento_afectable INT, id_punto_de_ruta INT);
CREATE TABLE clasifica (nombre_categoria TEXT, nombre_estado TEXT, nombre_municipio TEXT,
                        nombre_parroquia TEXT, nombre_hito TEXT);
CREATE TABLE custodia (nombre_estado TEXT, nombre_municipio TEXT, nombre_parroquia TEXT, nombre_hito TEXT,
                       rif_institucion TEXT);
CREATE TABLE ruta (nombre_estado TEXT, nombre_municipio TEXT, nombre_ruta TEXT);
CREATE TABLE compone (nombre_estado TEXT, nombre_municipio TEXT, nombre_ruta TEXT, id_punto_de_ruta INT, orden INT);
CREATE TABLE tematiza (nombre_estado TEXT, nombre_municipio TEXT, nombre_ruta TEXT, nombre_categoria TEXT);
CREATE TABLE via (nombre_estado TEXT, nombre_municipio TEXT, nombre_via TEXT, id_elemento_afectable INT);
CREATE TABLE tramo_de_via (nombre_estado TEXT, nombre_municipio TEXT, nombre_via TEXT, numero_tramo INT,
                           id_elemento_afectable INT);
CREATE TABLE se_despliega (ruta_nombre_estado TEXT, ruta_nombre_municipio TEXT, ruta_nombre_ruta TEXT,
                           via_nombre_estado TEXT, via_nombre_municipio TEXT, via_nombre_via TEXT);
CREATE TABLE incidencia (numero_reporte INT, estado TEXT, severidad TEXT, fecha_estimada_resolucion TEXT,
                         id_elemento_afectable INT);
"""

DC, MI = "Distrito Capital", "Miranda"
HITOS = [  # estado, municipio, parroquia, nombre, estado operativo, elemento, punto, categorías
    (DC, "Libertador", "Catedral", "Plaza Bolívar", "disponible", 100, 1, ("Plaza", "Monumento")),
    (DC, "Libertador", "Catedral", "Catedral de Caracas", "disponible", 101, 2, ("Iglesia", "Arquitectura")),
    (DC, "Libertador", "Altagracia", "Panteón", "clausurado temporalmente", None, 3, ("Monumento",)),
    (MI, "Chacao", "Chacao", "Plaza Francia", "en restauración", 102, 4, ("Plaza",)),
]
RUTAS = [  # estado, municipio, nombre, paradas (punto, orden), categorías
    (DC, "Libertador", "Casco Histórico", ((1, 1), (2, 2), (3, 3)), ("Monumento", "Casco")),
    (DC, "Libertador", "Centro Accesible", ((5, 1), (2, 2)), ("Arquitectura",)),   # punto 5 = parada, no hito
    (MI, "Chacao", "Ruta Altamira", ((4, 1),), ()),
]
VIAS = [(DC, "Libertador", "Av. Universidad", 200), (DC, "Libertador", "Calle Oeste 2", 201),
        (MI, "Sucre", "Av. Petare", 202)]
TRAMOS = [(DC, "Libertador", "Av. Universidad", 1, 210), (DC, "Libertador", "Av. Universidad", 2, 211)]
DESPLIEGUE = [("Casco Histórico", "Av. Universidad"), ("Casco Histórico", "Calle Oeste 2"),
              ("Centro Accesible", "Av. Universidad")]
INCIDENCIAS = [  # n.º, estado, severidad, elemento
    (1, "activa", "crítica", 201), (2, "activa", "baja", 210), (3, "preliminar", "media", 200),
    (4, "activa", "media", 101), (5, "resuelta", "baja", 100), (6, "activa", "media", 202),
    (7, "activa", "baja", 102),
]
CATEGORIAS = ("Plaza", "Monumento", "Iglesia", "Arquitectura", "Casco", "Museo")


def construir():
    bd = sqlite3.connect(":memory:")
    bd.executescript(DDL)
    bd.executemany("INSERT INTO categoria VALUES (?)", [(c,) for c in CATEGORIAS])
    bd.execute("INSERT INTO institucion VALUES ('G-1','Institución X')")
    for e, m, p, n, op, el, pt, cats in HITOS:
        bd.execute("INSERT INTO hito VALUES (?,?,?,?,?,?,?)", (e, m, p, n, op, el, pt))
        bd.executemany("INSERT INTO clasifica VALUES (?,?,?,?,?)", [(c, e, m, p, n) for c in cats])
    bd.execute("INSERT INTO custodia VALUES (?,?,?,?,?)", (DC, "Libertador", "Catedral", "Catedral de Caracas", "G-1"))
    for e, m, n, paradas, cats in RUTAS:
        bd.execute("INSERT INTO ruta VALUES (?,?,?)", (e, m, n))
        bd.executemany("INSERT INTO compone VALUES (?,?,?,?,?)", [(e, m, n, pt, o) for pt, o in paradas])
        bd.executemany("INSERT INTO tematiza VALUES (?,?,?,?)", [(e, m, n, c) for c in cats])
    bd.executemany("INSERT INTO via VALUES (?,?,?,?)", VIAS)
    bd.executemany("INSERT INTO tramo_de_via VALUES (?,?,?,?,?)", TRAMOS)
    for ruta, via in DESPLIEGUE:
        bd.execute("INSERT INTO se_despliega VALUES (?,?,?,?,?,?)", (DC, "Libertador", ruta, DC, "Libertador", via))
    bd.executemany("INSERT INTO incidencia VALUES (?,?,?,'2027-01-01',?)", INCIDENCIAS)
    bd.row_factory = lambda cur, fila: {d[0].lower(): v for d, v in zip(cur.description, fila)}
    return bd


def ejecutar(bd, nombre, f):
    sql_oracle = q.CONSULTAS_OBSERVATORIO[nombre]
    sql = sqlglot.transpile(sql_oracle, read="oracle", write="sqlite")[0]
    return bd.execute(sql, q._binds_observatorio(sql_oracle, f)).fetchall()


def correr(bd, f):
    ind = ejecutar(bd, "indicadores", f)[0]
    return dict(ind=ind, cat=ejecutar(bd, "por_categoria", f), brechas=ejecutar(bd, "brechas", f),
                inc=ejecutar(bd, "incidencias", f), hitos=ejecutar(bd, "hitos", f))


# ------------------------------------------------------------------ resultados calculados a mano
CASOS = []


def caso(nombre, filtros, hitos, rutas, incidencias, rutas_afectadas, por_cat, brechas, detalle_inc):
    CASOS.append((nombre, filtros, hitos, rutas, incidencias, rutas_afectadas, por_cat, brechas, detalle_inc))


F = lambda e, m=None, p=None, c=None: dict(estado=e, municipio=m, parroquia=p, categoria=c)  # noqa: E731

caso("Estado Distrito Capital", F(DC), 3, 2, 3, 2,
     {"Plaza": (1, 0, 0, 0), "Monumento": (1, 0, 1, 0), "Iglesia": (1, 0, 0, 0), "Arquitectura": (1, 0, 0, 0)},
     [("Museo", 0, 0, "Sin hitos ni rutas"), ("Iglesia", 1, 0, "Sin rutas"), ("Plaza", 1, 0, "Sin rutas"),
      ("Casco", 0, 1, "Sin hitos")],
     # n.º, severidad, tipo, elemento, institución custodia, cantidad y nombres de rutas afectadas
     [(1, "crítica", "via", "Calle Oeste 2", None, ["Casco Histórico (Libertador)"]),
      (4, "media", "hito", "Catedral de Caracas", "Institución X",
       ["Casco Histórico (Libertador)", "Centro Accesible (Libertador)"]),
      (2, "baja", "tramo", "Tramo 1 de Av. Universidad", None,
       ["Casco Histórico (Libertador)", "Centro Accesible (Libertador)"])])

caso("Parroquia Catedral (origen = primera parada de la ruta)", F(DC, "Libertador", "Catedral"), 2, 1, 3, 1,
     {"Plaza": (1, 0, 0, 0), "Monumento": (1, 0, 0, 0), "Iglesia": (1, 0, 0, 0), "Arquitectura": (1, 0, 0, 0)},
     [("Museo", 0, 0, "Sin hitos ni rutas"), ("Arquitectura", 1, 0, "Sin rutas"), ("Iglesia", 1, 0, "Sin rutas"),
      ("Plaza", 1, 0, "Sin rutas"), ("Casco", 0, 1, "Sin hitos")],
     [(1, "crítica", "via", "Calle Oeste 2", None, ["Casco Histórico (Libertador)"]),
      (4, "media", "hito", "Catedral de Caracas", "Institución X",
       ["Casco Histórico (Libertador)", "Centro Accesible (Libertador)"]),
      (2, "baja", "tramo", "Tramo 1 de Av. Universidad", None,
       ["Casco Histórico (Libertador)", "Centro Accesible (Libertador)"])])

caso("Parroquia Catedral + categoría Iglesia", F(DC, "Libertador", "Catedral", "Iglesia"), 1, 0, 1, 0,
     {"Iglesia": (1, 0, 0, 0)},
     [("Iglesia", 1, 0, "Sin rutas")],
     [(4, "media", "hito", "Catedral de Caracas", "Institución X",
       ["Casco Histórico (Libertador)", "Centro Accesible (Libertador)"])])

caso("Estado Distrito Capital + categoría Monumento", F(DC, None, None, "Monumento"), 2, 1, 2, 1,
     {"Monumento": (1, 0, 1, 0)},
     [],  # Monumento tiene 2 hitos y 1 ruta en el territorio: no hay brecha
     [(1, "crítica", "via", "Calle Oeste 2", None, ["Casco Histórico (Libertador)"]),
      (2, "baja", "tramo", "Tramo 1 de Av. Universidad", None,
       ["Casco Histórico (Libertador)", "Centro Accesible (Libertador)"])])

caso("Municipio Sucre de Miranda (solo vías, sin hitos ni rutas)", F(MI, "Sucre"), 0, 0, 1, 0, {},
     [(c, 0, 0, "Sin hitos ni rutas") for c in sorted(CATEGORIAS)],
     [(6, "media", "via", "Av. Petare", None, [])])

caso("Estado Miranda", F(MI), 1, 1, 2, 1, {"Plaza": (0, 1, 0, 0)},
     [("Arquitectura", 0, 0, "Sin hitos ni rutas"), ("Casco", 0, 0, "Sin hitos ni rutas"),
      ("Iglesia", 0, 0, "Sin hitos ni rutas"), ("Monumento", 0, 0, "Sin hitos ni rutas"),
      ("Museo", 0, 0, "Sin hitos ni rutas"), ("Plaza", 1, 0, "Sin rutas")],
     [(6, "media", "via", "Av. Petare", None, []),
      (7, "baja", "hito", "Plaza Francia", None, ["Ruta Altamira (Chacao)"])])

caso("Estado sin datos", F("Zulia"), 0, 0, 0, 0, {},
     [(c, 0, 0, "Sin hitos ni rutas") for c in sorted(CATEGORIAS)], [])


def main():
    bd = construir()
    fallos = []
    for nombre, f, hitos, rutas, incs, afect, por_cat, brechas, detalle in CASOS:
        try:
            r = correr(bd, f)
            ind = r["ind"]
            assert (ind["hitos"], ind["rutas"], ind["incidencias"], ind["rutas_afectadas"]) == \
                   (hitos, rutas, incs, afect), f"indicadores {ind}"
            got = {c["nombre_categoria"]: (c["disponible"], c["en_restauracion"], c["clausurado"], c["cerrado"])
                   for c in r["cat"]}
            assert got == por_cat, f"hitos por categoría {got}"
            assert all(c["total"] == sum(got[c["nombre_categoria"]]) for c in r["cat"]), "totales"
            gb = [(b["nombre_categoria"], b["n_hitos"], b["n_rutas"], b["brecha"].rstrip()) for b in r["brechas"]]
            assert gb == brechas, f"brechas {gb}"
            gi = []
            for i in r["inc"]:
                nombres = sorted(i["rutas"].split("; ")) if i["rutas"] else []
                assert i["n_rutas"] == len(nombres), f"n_rutas {i}"
                gi.append((i["numero_reporte"], i["severidad"], i["tipo"].rstrip(), i["elemento"],
                           i["custodia"], nombres))
            assert gi == detalle, f"incidencias {gi}"
            assert len(r["hitos"]) == hitos, "detalle de hitos"
            print("OK     " + nombre)
        except Exception as exc:  # noqa: BLE001
            fallos.append(nombre)
            print(f"FALLO  {nombre}  ->  {type(exc).__name__}: {exc}")
    # La institución custodia solo se informa cuando el elemento afectado es un hito.
    r = correr(bd, F(DC))
    assert all(i["custodia"] is None for i in r["inc"] if i["tipo"].rstrip() != "hito")
    # El detalle de hitos informa la institución responsable.
    r = correr(bd, F(DC, "Libertador", "Catedral"))
    inst = {h["nombre_hito"]: h["instituciones"] for h in r["hitos"]}
    assert inst == {"Plaza Bolívar": None, "Catedral de Caracas": "Institución X"}, inst
    print("OK     Detalle de hitos con institución responsable")
    print(f"\n{len(CASOS) + 1 - len(fallos)} correctas, {len(fallos)} con fallo.")
    sys.exit(1 if fallos else 0)


main()
