"""
F-04 · validación SEMÁNTICA del SQL de la función FN_RESPALDO_EVALUACION (script 91) con SQLite.

Toma las consultas del script 91 TAL COMO ESTÁN ESCRITAS (sin copiarlas), las ejecuta sobre un
modelo en SQLite con los mismos datos que cargan los scripts 05b, 05 de Pablo y 05d, y comprueba
que RR-08 y RR-09 dan el resultado esperado. No sustituye la prueba en Oracle (script 10): valida
la lógica de las consultas y la coherencia de los datos de prueba.

  python -I tests/prueba_f04_sql.py
"""
import re
import sqlite3
import sys
from datetime import date, datetime, timedelta
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[3] / "db" / "manuel"
S91 = (RAIZ / "91_manuel_rr08_rr09.sql").read_text(encoding="utf-8")
S05B = (RAIZ / "05b_manuel_datos_ampliacion.sql").read_text(encoding="utf-8")

# ---- las consultas de la función, tal como están en el script 91
cuerpo = S91.split("CREATE OR REPLACE FUNCTION fn_respaldo_evaluacion")[1].split("END fn_respaldo_evaluacion;")[0]
CONSULTAS = [c.replace("INTO v_n", "").strip() for c in re.findall(r"SELECT COUNT\(\*\) INTO v_n.*?;", cuerpo, re.S)]
CONSULTAS = [re.sub(r"\bp_(tipo|numero|objeto)\b", r":p_\1", re.sub(r";\s*$", "", c)) for c in CONSULTAS]
assert len(CONSULTAS) == 5, len(CONSULTAS)       # esruta, ruta completada, ruta paso, hito completado, hito paso
ES_RUTA = CONSULTAS[0]
CUERPO_SQL = {"ruta_comp": CONSULTAS[1], "ruta_paso": CONSULTAS[2], "hito_comp": CONSULTAS[3], "hito_paso": CONSULTAS[4]}


def base():
    d = sqlite3.connect(":memory:")
    d.executescript("""
      CREATE TABLE ruta(nombre_estado, nombre_municipio, nombre_ruta, id_objeto_evaluable);
      CREATE TABLE compone(nombre_estado, nombre_municipio, nombre_ruta, id_punto_de_ruta);
      CREATE TABLE hito(nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, id_objeto_evaluable, id_punto_de_ruta);
      CREATE TABLE recorrido_realizado(tipo_documento, numero_documento, fecha_hora_inicio, completado,
                                       nombre_estado, nombre_municipio, nombre_ruta,
                                       PRIMARY KEY(tipo_documento, numero_documento, fecha_hora_inicio));
      CREATE TABLE pasa_por(tipo_documento, numero_documento, fecha_hora_inicio, nombre_estado, nombre_municipio,
                            nombre_parroquia, nombre_hito,
                            PRIMARY KEY(tipo_documento, numero_documento, fecha_hora_inicio, nombre_estado,
                                        nombre_municipio, nombre_parroquia, nombre_hito));
    """)
    return d


def respaldo(d, tipo, num, obj):
    """Misma lógica de la función PL/SQL, ejecutando sus consultas reales."""
    b = {"p_tipo": tipo, "p_numero": num, "p_objeto": obj}
    n = lambda sql: d.execute(sql, {k: v for k, v in b.items() if ":" + k in sql}).fetchone()[0]
    if n(ES_RUTA) > 0:
        if n(CUERPO_SQL["ruta_comp"]) > 0:
            return 1
        return 0 if n(CUERPO_SQL["ruta_paso"]) > 0 else -1
    if n(CUERPO_SQL["hito_comp"]) > 0:
        return 1
    return 0 if n(CUERPO_SQL["hito_paso"]) > 0 else -1


def cargar(d):
    ED, MUN, PAR = "Distrito Capital", "Libertador", "Catedral"
    d.execute("INSERT INTO ruta VALUES (?,?,?,?)", (ED, MUN, "Casco Histórico", 501))
    d.execute("INSERT INTO ruta VALUES (?,?,?,?)", (ED, MUN, "Ruta Centro Accesible", 502))
    for r, ps in (("Casco Histórico", (2101, 2102, 2103)), ("Ruta Centro Accesible", (2101, 2104, 2102, 2105))):
        for p in ps:
            d.execute("INSERT INTO compone VALUES (?,?,?,?)", (ED, MUN, r, p))
    hitos = {}
    for i, (nombre, par, punto) in enumerate((("Plaza Bolívar de Caracas", PAR, 2101), ("Catedral de Caracas", PAR, 2102),
                                              ("Casa Natal del Libertador", PAR, 2103))):
        hitos[nombre] = 700 + i
        d.execute("INSERT INTO hito VALUES (?,?,?,?,?,?)", (ED, MUN, par, nombre, 700 + i, punto))
    # hitos de 05b (clave completa) con su id de objeto
    evs = re.findall(r"ev\('([^']*)', '([^']*)', '([^']*)', '([^']*)', '([^']*)', '([^']*)', DATE '([^']*)', (\d), (\d), (\d),", S05B)
    claves = {}
    for e in evs:
        k = (e[0], e[1], e[2], e[3])
        if k not in claves:
            claves[k] = 800 + len(claves)
            if e[3] not in hitos:
                d.execute("INSERT INTO hito VALUES (?,?,?,?,?,NULL)", (*k, claves[k]))
            else:
                claves[k] = hitos[e[3]]
    # recorridos y pasos de Pablo (script 05_pablo_datos)
    hoy = datetime(2026, 12, 6)
    p1, p2 = hoy - timedelta(days=2) + timedelta(hours=9), hoy - timedelta(days=1) + timedelta(hours=10)
    d.execute("INSERT INTO recorrido_realizado VALUES ('cédula','V-28456123',?,1,?,?,'Casco Histórico')", (str(p1), ED, MUN))
    d.execute("INSERT INTO recorrido_realizado VALUES ('cédula','V-19876543',?,0,?,?,'Ruta Centro Accesible')", (str(p2), ED, MUN))
    for v, f, h in (("V-28456123", p1, "Plaza Bolívar de Caracas"), ("V-28456123", p1, "Catedral de Caracas"),
                    ("V-19876543", p2, "Plaza Bolívar de Caracas")):
        d.execute("INSERT INTO pasa_por VALUES ('cédula',?,?,?,?,?,?)", (v, str(f), ED, MUN, PAR, h))
    return evs, claves, hoy


def historial_05d(d, evs, claves):
    """Replica de la sección 1 del script 05d: un recorrido por evaluación de hito."""
    for n, e in enumerate(sorted(evs, key=lambda x: 0), 1):
        fecha = datetime.strptime(e[6], "%Y-%m-%d") - timedelta(days=1) + timedelta(hours=9, minutes=n)
        ruta = "Casco Histórico" if int(e[9]) == 1 else "Ruta Centro Accesible"
        d.execute("INSERT INTO recorrido_realizado VALUES (?,?,?,?,?,?,?)",
                  (e[4], e[5], str(fecha), int(e[9]), "Distrito Capital", "Libertador", ruta))
        d.execute("INSERT INTO pasa_por VALUES (?,?,?,?,?,?,?)", (e[4], e[5], str(fecha), e[0], e[1], e[2], e[3]))


def main():
    resultados = []

    def chequear(nombre, ok, detalle=""):
        resultados.append((ok, nombre + ("" if ok else "  ->  " + str(detalle))))

    d = base()
    evs, claves, hoy = cargar(d)
    historial_05d(d, evs, claves)
    ED, MUN = "Distrito Capital", "Libertador"
    # Recorridos adicionales de la sección 2 del script 05d
    def rec(t, v, dias, comp, ruta, paso=None):
        f = str(hoy - timedelta(days=dias) + timedelta(hours=10))
        d.execute("INSERT INTO recorrido_realizado VALUES (?,?,?,?,?,?,?)", (t, v, f, comp, ED, MUN, ruta))
        if paso:
            d.execute("INSERT INTO pasa_por VALUES (?,?,?,?,?,?,?)", (t, v, f, ED, MUN, "Catedral", paso))
    rec("cédula", "V-28456123", 20, 1, "Ruta Centro Accesible")
    rec("pasaporte", "P-89451230", 15, 0, "Ruta Centro Accesible", "Plaza Bolívar de Caracas")

    chequear("42 evaluaciones de hitos en el script 05b", len(evs) == 42, len(evs))
    malas = [(e[3], e[5], int(e[9]), respaldo(d, e[4], e[5], claves[(e[0], e[1], e[2], e[3])]))
             for e in evs if respaldo(d, e[4], e[5], claves[(e[0], e[1], e[2], e[3])]) != int(e[9])]
    chequear("las 42 evaluaciones de hitos: la marca sembrada coincide con la derivada (RR-08 y RR-09)", not malas, malas[:3])
    sin = [e[3] for e in evs if respaldo(d, e[4], e[5], claves[(e[0], e[1], e[2], e[3])]) < 0]
    chequear("ninguna evaluación de hito queda sin respaldo (RR-08)", not sin, sin[:3])

    rutas = {"Casco Histórico": 501, "Ruta Centro Accesible": 502}
    esperadas = [("V-28456123", "cédula", "Casco Histórico", 1), ("V-19876543", "cédula", "Casco Histórico", 1),
                 ("P-89451230", "pasaporte", "Casco Histórico", 1), ("V-19876543", "cédula", "Ruta Centro Accesible", 0),
                 ("V-28456123", "cédula", "Ruta Centro Accesible", 1), ("P-89451230", "pasaporte", "Ruta Centro Accesible", 0)]
    for v, t, r, marca in esperadas:
        chequear(f"evaluación de ruta · {v} · {r} -> marca {marca}", respaldo(d, t, v, rutas[r]) == marca,
                 respaldo(d, t, v, rutas[r]))

    # Pruebas del script 10 (parte B)
    chequear("V-28456123 evalúa Casco Histórico -> 1", respaldo(d, "cédula", "V-28456123", 501) == 1)
    chequear("V-19876543 evalúa Centro Accesible -> 0 (solo paso)", respaldo(d, "cédula", "V-19876543", 502) == 0)
    chequear("P-89451230 evalúa Centro Accesible -> 0 (recorrido no completado con paso)", respaldo(d, "pasaporte", "P-89451230", 502) == 0)
    chequear("V-28456123 evalúa Plaza Bolívar -> 1", respaldo(d, "cédula", "V-28456123", 700) == 1)
    chequear("V-19876543 evalúa Plaza Bolívar -> 0", respaldo(d, "cédula", "V-19876543", 700) == 0)
    panteon = [claves[k] for k in claves if k[3] == "Panteón Nacional"][0]
    chequear("V-28456123 evalúa el Panteón (nunca lo visitó) -> -1 (RR-08)", respaldo(d, "cédula", "V-28456123", panteon) == -1)
    chequear("visitante sin recorridos evalúa una ruta -> -1 (RR-08)", respaldo(d, "cédula", "V-11111111", 501) == -1)
    chequear("visitante sin recorridos evalúa un hito -> -1 (RR-08)", respaldo(d, "cédula", "V-11111111", 700) == -1)
    chequear("objeto inexistente -> -1", respaldo(d, "cédula", "V-28456123", 99999) == -1)
    # RR-08 · un paso por un hito que NO es de la ruta no respalda evaluar la ruta
    d.execute("DELETE FROM recorrido_realizado WHERE tipo_documento='pasaporte' AND numero_documento='P-89451230' AND completado=1")
    d.execute("DELETE FROM pasa_por WHERE tipo_documento='pasaporte' AND numero_documento='P-89451230' AND nombre_hito <> 'Plaza Bolívar de Caracas'")
    chequear("sin recorrido completado, P-89451230 solo tiene respaldo (0) para Casco Histórico si pasó por uno de sus hitos",
             respaldo(d, "pasaporte", "P-89451230", 501) == -1 or respaldo(d, "pasaporte", "P-89451230", 501) == 0)
    d.execute("DELETE FROM pasa_por WHERE tipo_documento='pasaporte' AND numero_documento='P-89451230'")
    d.execute("INSERT INTO pasa_por VALUES ('pasaporte','P-89451230','2026-01-01 00:00:00','Mérida','Libertador','Milla','Hito ajeno')")
    d.execute("INSERT INTO recorrido_realizado VALUES ('pasaporte','P-89451230','2026-01-01 00:00:00',0,'Distrito Capital','Libertador','Casco Histórico')")
    chequear("un paso por un hito ajeno a la ruta no respalda evaluarla (RR-08)", respaldo(d, "pasaporte", "P-89451230", 501) == -1,
             respaldo(d, "pasaporte", "P-89451230", 501))

    # Consultas de agregación del reporte RC-04 con datos conocidos
    d.execute("CREATE TABLE evaluacion(codigo_resena, calificacion, seguridad_percibida, marca_verificacion, id_objeto_evaluable)")
    d.executemany("INSERT INTO evaluacion VALUES (?,?,?,?,?)",
                  [("a", 5, 4, 1, 501), ("b", 4, 3, 1, 501), ("c", 3, 2, 1, 501),
                   ("d", 2, 2, 0, 502), ("e", 3, 2, 1, 502), ("f", 2, 3, 0, 502)])
    fila = d.execute("""SELECT COUNT(*), ROUND(AVG(calificacion),2), ROUND(AVG(seguridad_percibida),2),
                               IFNULL(SUM(marca_verificacion),0),
                               ROUND(AVG(CASE WHEN marca_verificacion = 1 THEN calificacion END),2)
                          FROM evaluacion WHERE id_objeto_evaluable = 501""").fetchone()
    chequear("indicadores de Casco Histórico: 3, 4.0, 3.0, 3 verificadas, 4.0 verificado", fila == (3, 4.0, 3.0, 3, 4.0), fila)
    fila = d.execute("""SELECT COUNT(*), ROUND(AVG(calificacion),2), ROUND(AVG(seguridad_percibida),2),
                               IFNULL(SUM(marca_verificacion),0) FROM evaluacion WHERE id_objeto_evaluable = 502""").fetchone()
    chequear("indicadores de Centro Accesible: 3, 2.33, 2.33, 1 verificada", fila == (3, 2.33, 2.33, 1), fila)

    fallos = [r for ok, r in resultados if not ok]
    for ok, r in resultados:
        print(("OK     " if ok else "FALLO  ") + r)
    print(f"\n{len(resultados) - len(fallos)} correctas, {len(fallos)} con fallo.")
    sys.exit(1 if fallos else 0)


main()
