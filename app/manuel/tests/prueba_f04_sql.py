"""
F-04 · validación SEMÁNTICA de RR-08 y RR-09 con SQLite, sobre los datos REALES de los scripts.

Lee los scripts de siembra tal como están en el repositorio (no copia sus valores):
  * db/pablo/05_pablo_datos.sql        rutas, COMPONE, recorridos y pasos de Pablo
  * db/manuel/05_manuel_datos.sql y 05b  hitos, puntos de ruta asignados y las 42 evaluaciones de hitos
  * db/manuel/05d                      historial de recorridos y evaluaciones de rutas
y ejecuta las consultas de la función FN_RESPALDO_EVALUACION del script 91 TAL COMO ESTÁN ESCRITAS.
Comprueba que toda evaluación sembrada cumple RR-08 y que su marca coincide con la derivada (RR-09),
y que mis scripts cumplen el contrato que exige pablo/05_pablo_datos.sql (puntos y elementos asignados).
No sustituye la prueba en Oracle (script 10): valida la lógica de las consultas y la coherencia de los datos.

  python -I tests/prueba_f04_sql.py
"""
import re
import sqlite3
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[3] / "db"
leer = lambda ruta: (RAIZ / ruta).read_text(encoding="utf-8")
S91, S05, S05B, S05D, SP = (leer("manuel/91_manuel_rr08_rr09.sql"), leer("manuel/05_manuel_datos.sql"),
                            leer("manuel/05b_manuel_datos_ampliacion.sql"),
                            leer("manuel/05d_manuel_recorridos_evaluaciones.sql"),
                            leer("pablo/05_pablo_datos.sql"))

# ---- las consultas de la función, tal como están en el script 91
cuerpo = S91.split("CREATE OR REPLACE FUNCTION fn_respaldo_evaluacion")[1].split("END fn_respaldo_evaluacion;")[0]
CONSULTAS = [re.sub(r"\bp_(tipo|numero|objeto)\b", r":p_\1", re.sub(r";\s*$", "", c.replace("INTO v_n", "").strip()))
             for c in re.findall(r"SELECT COUNT\(\*\) INTO v_n.*?;", cuerpo, re.S)]
assert len(CONSULTAS) == 5, len(CONSULTAS)       # es ruta, ruta completada, ruta paso, hito completado, hito paso
ES_RUTA, RUTA_COMP, RUTA_PASO, HITO_COMP, HITO_PASO = CONSULTAS


def respaldo(d, tipo, num, obj):
    """Misma lógica de la función PL/SQL, ejecutando sus consultas reales. 1, 0 o -1."""
    n = lambda sql: d.execute(sql, {k: v for k, v in dict(p_tipo=tipo, p_numero=num, p_objeto=obj).items()
                                    if ":" + k in sql}).fetchone()[0]
    if n(ES_RUTA) > 0:
        if n(RUTA_COMP) > 0:
            return 1
        return 0 if n(RUTA_PASO) > 0 else -1
    if n(HITO_COMP) > 0:
        return 1
    return 0 if n(HITO_PASO) > 0 else -1


def lit(s):  # '…''…' -> …'…
    return s.replace("''", "'")


def cargar():
    d = sqlite3.connect(":memory:")
    d.executescript("""
      CREATE TABLE ruta(nombre_estado, nombre_municipio, nombre_ruta, id_objeto_evaluable);
      CREATE TABLE compone(nombre_estado, nombre_municipio, nombre_ruta, id_punto_de_ruta, orden);
      CREATE TABLE hito(nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, id_objeto_evaluable, id_punto_de_ruta, id_elemento_afectable);
      CREATE TABLE recorrido_realizado(tipo_documento, numero_documento, fecha_hora_inicio, completado,
                                       nombre_estado, nombre_municipio, nombre_ruta,
                                       PRIMARY KEY(tipo_documento, numero_documento, fecha_hora_inicio));
      CREATE TABLE pasa_por(tipo_documento, numero_documento, fecha_hora_inicio, nombre_estado, nombre_municipio,
                            nombre_parroquia, nombre_hito,
                            PRIMARY KEY(tipo_documento, numero_documento, fecha_hora_inicio, nombre_estado,
                                        nombre_municipio, nombre_parroquia, nombre_hito));
    """)
    info = {}
    # --- hitos: los del contrato de Pablo, los registrados en 05b y los evaluados
    contrato_p = re.findall(r"nombre_estado = '([^']*)' AND nombre_municipio = '([^']*)' AND nombre_parroquia = '([^']*)' "
                            r"AND nombre_hito = '([^']*)' AND id_punto_de_ruta = (\d+)\)", SP)
    contrato_e = re.findall(r"nombre_estado = '([^']*)' AND nombre_municipio = '([^']*)' AND nombre_parroquia = '([^']*)' "
                            r"AND nombre_hito = '([^']*)' AND id_elemento_afectable = (\d+)\)", SP)
    evs = re.findall(r"\n  ev\('([^']*)', '([^']*)', '([^']*)', '([^']*)', '([^']*)', '([^']*)', DATE '([^']*)', (\d), (\d), (\d),", S05B)
    hitos = {}
    for t in [c[:4] for c in contrato_p + contrato_e] + [e[:4] for e in evs]:
        hitos.setdefault(tuple(map(lit, t)), 800 + len(hitos))
    # puntos: 2101-2103 (script 05) y 2111-2135 (bloque 4b de 05b)
    puntos = {}
    for n, h in ((2101, "Plaza Bolívar de Caracas"), (2102, "Catedral de Caracas"), (2103, "Casa Natal del Libertador")):
        assert re.search(r"UPDATE hito SET id_punto_de_ruta = %d\s+WHERE[^;]*nombre_hito = '%s'" % (n, re.escape(h)), S05), n
        puntos[n] = ("Distrito Capital", "Libertador", "Catedral", h)
    for e, m, p, h, n in re.findall(r"\n  punto\('([^']*)', '([^']*)', '([^']*)', '([^']*)', (\d+)\);", S05B):
        puntos[int(n)] = tuple(map(lit, (e, m, p, h)))
    elementos = {int(n): tuple(map(lit, (e, m, p, h)))
                 for e, m, p, h, n in re.findall(r"\n  elemento\('([^']*)', '([^']*)', '([^']*)', '([^']*)', (\d+)\);", S05B)}
    info.update(puntos=puntos, elementos=elementos, contrato_p=contrato_p, contrato_e=contrato_e)
    for k, obj in hitos.items():
        punto = next((n for n, kk in puntos.items() if kk == k), None)
        elem = next((n for n, kk in elementos.items() if kk == k), None)
        d.execute("INSERT INTO hito VALUES (?,?,?,?,?,?,?)", (*k, obj, punto, elem))
    # --- rutas, compone (Pablo)
    rutas = re.findall(r"\n  crear_ruta_(?:fija|dinamica)\('([^']*)', '([^']*)', '([^']*)'", SP)
    for i, (e, m, r) in enumerate(rutas):
        d.execute("INSERT INTO ruta VALUES (?,?,?,?)", (e, m, r, 500 + i))
    for e, m, r, p, o in re.findall(r"INTO compone VALUES \('([^']*)', '([^']*)', '([^']*)', (\d+), (\d+)\)", SP):
        d.execute("INSERT INTO compone VALUES (?,?,?,?,?)", (e, m, r, int(p), int(o)))
    info["rutas"] = rutas
    # --- recorridos y pasos de Pablo (la fecha se toma como texto: es la clave)
    for t, n, f, c, e, m, r in re.findall(r"INTO recorrido_realizado VALUES \('([^']*)', '([^']*)', (.+?), (\d), '([^']*)', '([^']*)', '([^']*)'\)", SP):
        d.execute("INSERT INTO recorrido_realizado VALUES (?,?,?,?,?,?,?)", (t, n, f.strip(), int(c), e, m, r))
    for t, n, f, e, m, p, h in re.findall(r"INTO pasa_por VALUES \('([^']*)', '([^']*)', (.+?), '([^']*)', '([^']*)', '([^']*)', '([^']*)'\)", SP):
        d.execute("INSERT INTO pasa_por VALUES (?,?,?,?,?,?,?)", (t, n, f.strip(), e, m, p, h))
    info["n_rec_pablo"] = d.execute("SELECT COUNT(*) FROM recorrido_realizado").fetchone()[0]
    # --- script 05d: historial de recorridos (sección 1) y recorridos adicionales (sección 2)
    for n, e in enumerate(sorted(evs, key=lambda x: 0), 1):
        ruta = "Casco Histórico" if int(e[9]) == 1 else "Ruta Centro Accesible"
        f = f"hist:{e[6]}:{n}"
        d.execute("INSERT INTO recorrido_realizado VALUES (?,?,?,?,?,?,?)", (e[4], e[5], f, int(e[9]), "Distrito Capital", "Libertador", ruta))
        d.execute("INSERT INTO pasa_por VALUES (?,?,?,?,?,?,?)", (e[4], e[5], f, e[0], e[1], e[2], lit(e[3])))
    for t, n, f, c, r in re.findall(r"\n  recorrido\('([^']*)',\s+'([^']*)', (TRUNC\(SYSDATE\) - \d+ \+ \d+ / 24), (\d), (c_\w+)\);", S05D):
        d.execute("INSERT INTO recorrido_realizado VALUES (?,?,?,?,?,?,?)",
                  (t, n, f, int(c), "Distrito Capital", "Libertador", {"c_casco": "Casco Histórico", "c_centro": "Ruta Centro Accesible"}[r]))
    for t, n, f in re.findall(r"\n  paso_plaza\('([^']*)', '([^']*)', (TRUNC\(SYSDATE\) - \d+ \+ \d+ / 24)\);", S05D):
        d.execute("INSERT INTO pasa_por VALUES (?,?,?,?,?,?,?)", (t, n, f, "Distrito Capital", "Libertador", "Catedral", "Plaza Bolívar de Caracas"))
    # --- evaluaciones de rutas (05d)
    llamadas = re.findall(r"evaluar_ruta\('(RES-\d+)', TRUNC\(SYSDATE\) - \d+,\s+'([^']*)',\s+'([^']*)', (c_\w+|'[^']*'),\s+(\d), (\d), (\d),\s*\n?\s*'[^']*'(?:, '([^']*)', '([^']*)')?\);", S05D)
    info["evs_ruta"] = []
    for cod, t, n, r, cal, seg, m, e, mu in llamadas:
        r = {"c_casco": "Casco Histórico", "c_centro": "Ruta Centro Accesible"}.get(r, r.strip("'"))
        e, mu = e or "Distrito Capital", mu or "Libertador"
        obj = d.execute("SELECT id_objeto_evaluable FROM ruta WHERE nombre_estado=? AND nombre_municipio=? AND nombre_ruta=?", (e, mu, r)).fetchone()
        info["evs_ruta"].append((cod, t, n, r, obj[0] if obj else None, int(cal), int(seg), int(m)))
    info["evs_hito"] = [(e[4], e[5], hitos[tuple(map(lit, e[:4]))], int(e[9]), lit(e[3])) for e in evs]
    info["hitos"] = hitos
    return d, info


def main():
    resultados = []

    def chequear(nombre, ok, detalle=""):
        resultados.append((ok, nombre + ("" if ok else "  ->  " + str(detalle))))

    d, info = cargar()
    chequear("42 evaluaciones de hitos en 05b", len(info["evs_hito"]) == 42, len(info["evs_hito"]))
    chequear("18 rutas y los recorridos de Pablo leídos de su script", len(info["rutas"]) == 18 and info["n_rec_pablo"] == 12,
             (len(info["rutas"]), info["n_rec_pablo"]))
    chequear("15 evaluaciones de rutas en 05d (RES-0043 a RES-0057)", len(info["evs_ruta"]) == 15
             and [e[0] for e in info["evs_ruta"]] == [f"RES-{i:04d}" for i in range(43, 58)], [e[0] for e in info["evs_ruta"]])

    # --- contrato con pablo/05_pablo_datos.sql
    faltan_p = [c for c in info["contrato_p"] if info["puntos"].get(int(c[4])) != tuple(map(lit, c[:4]))]
    chequear("contrato de Pablo: los 28 hitos con puntos 2101-2103 y 2111-2135 asignados por mis scripts",
             len(info["contrato_p"]) == 28 and not faltan_p, faltan_p[:3])
    faltan_e = [c for c in info["contrato_e"] if info["elementos"].get(int(c[4])) != tuple(map(lit, c[:4]))]
    chequear("contrato de Pablo: los 3 hitos con elementos afectables 2251-2253 asignados por mis scripts",
             len(info["contrato_e"]) == 3 and not faltan_e, faltan_e[:3])

    # --- RR-08 y RR-09 sobre toda la siembra
    malas, sin = [], []
    for t, n, obj, marca, h in info["evs_hito"]:
        r = respaldo(d, t, n, obj)
        if r < 0: sin.append((h, n))
        elif r != marca: malas.append((h, n, marca, r))
    chequear("42 evaluaciones de hitos: todas con respaldo (RR-08)", not sin, sin[:3])
    chequear("42 evaluaciones de hitos: la marca sembrada coincide con la derivada (RR-09)", not malas, malas[:3])
    sin, malas = [], []
    for cod, t, n, r, obj, cal, seg, marca in info["evs_ruta"]:
        if obj is None: sin.append((cod, r)); continue
        x = respaldo(d, t, n, obj)
        if x < 0: sin.append((cod, r, n))
        elif x != marca: malas.append((cod, r, n, marca, x))
    chequear("15 evaluaciones de rutas: todas con respaldo (RR-08)", not sin, sin[:3])
    chequear("15 evaluaciones de rutas: la marca sembrada coincide con la derivada (RR-09)", not malas, malas[:3])

    # --- casos del script 10 (parte B) sobre los datos reales
    obj = lambda r: d.execute("SELECT id_objeto_evaluable FROM ruta WHERE nombre_ruta=?", (r,)).fetchone()[0]
    h = lambda nombre: info["hitos"][next(k for k in info["hitos"] if k[3] == nombre)]
    chequear("V-28456123 evalúa Casco Histórico -> 1", respaldo(d, "cédula", "V-28456123", obj("Casco Histórico")) == 1)
    chequear("V-19876543 evalúa Centro Accesible -> 0 (solo paso)", respaldo(d, "cédula", "V-19876543", obj("Ruta Centro Accesible")) == 0)
    chequear("V-28456123 evalúa Plaza Bolívar de Caracas -> 1", respaldo(d, "cédula", "V-28456123", h("Plaza Bolívar de Caracas")) == 1)
    chequear("V-19876543 evalúa Plaza Bolívar de Caracas -> 1 (pasó por ella en su recorrido completado de Casco Histórico)", respaldo(d, "cédula", "V-19876543", h("Plaza Bolívar de Caracas")) == 1)
    chequear("V-28456123 evalúa el Panteón Nacional -> 1 (Pablo registró su paso en un recorrido completado)",
             respaldo(d, "cédula", "V-28456123", h("Panteón Nacional")) == 1)
    chequear("V-28456123 evalúa Casa Guipuzcoana (nunca la visitó) -> -1 (RR-08)",
             respaldo(d, "cédula", "V-28456123", h("Casa Guipuzcoana")) == -1)
    chequear("visitante sin recorridos evalúa una ruta o un hito -> -1 (RR-08)",
             respaldo(d, "cédula", "V-11111111", obj("Casco Histórico")) == -1 and respaldo(d, "cédula", "V-11111111", h("Panteón Nacional")) == -1)
    chequear("objeto inexistente -> -1", respaldo(d, "cédula", "V-28456123", 99999) == -1)
    # un paso por un hito ajeno a la ruta no respalda evaluarla
    d.execute("INSERT INTO recorrido_realizado VALUES ('cédula','V-77777777','x',0,'Distrito Capital','Libertador','Casco Histórico')")
    d.execute("INSERT INTO pasa_por VALUES ('cédula','V-77777777','x','Zulia','Maracaibo','Bolívar','Teatro Baralt')")
    chequear("un paso por un hito ajeno a la ruta no respalda evaluarla (RR-08)",
             respaldo(d, "cédula", "V-77777777", obj("Casco Histórico")) == -1)
    d.execute("INSERT INTO pasa_por VALUES ('cédula','V-77777777','x','Distrito Capital','Libertador','Catedral','Catedral de Caracas')")
    chequear("el paso por un hito de la ruta, sin completar el recorrido, respalda sin verificar (0)",
             respaldo(d, "cédula", "V-77777777", obj("Casco Histórico")) == 0)

    # --- promedios del reporte RC-04 (consulta agregada con datos conocidos)
    d.execute("CREATE TABLE evaluacion(codigo_resena, calificacion, seguridad_percibida, marca_verificacion, id_objeto_evaluable)")
    d.executemany("INSERT INTO evaluacion VALUES (?,?,?,?,?)",
                  [("a", 5, 4, 1, 1), ("b", 4, 3, 1, 1), ("c", 3, 2, 1, 1), ("d", 2, 2, 0, 2), ("e", 3, 2, 1, 2), ("f", 2, 3, 0, 2)])
    fila = d.execute("""SELECT COUNT(*), ROUND(AVG(calificacion),2), ROUND(AVG(seguridad_percibida),2), IFNULL(SUM(marca_verificacion),0),
                               ROUND(AVG(CASE WHEN marca_verificacion = 1 THEN calificacion END),2)
                          FROM evaluacion WHERE id_objeto_evaluable = 1""").fetchone()
    chequear("indicadores: 3 evaluaciones, 4.0, 3.0, 3 verificadas, 4.0 verificado", fila == (3, 4.0, 3.0, 3, 4.0), fila)
    fila = d.execute("""SELECT COUNT(*), ROUND(AVG(calificacion),2), ROUND(AVG(seguridad_percibida),2), IFNULL(SUM(marca_verificacion),0)
                          FROM evaluacion WHERE id_objeto_evaluable = 2""").fetchone()
    chequear("indicadores: 3 evaluaciones, 2.33, 2.33, 1 verificada", fila == (3, 2.33, 2.33, 1), fila)

    fallos = [r for ok, r in resultados if not ok]
    for ok, r in resultados:
        print(("OK     " if ok else "FALLO  ") + r)
    print(f"\n{len(resultados) - len(fallos)} correctas, {len(fallos)} con fallo.")
    sys.exit(1 if fallos else 0)


main()
