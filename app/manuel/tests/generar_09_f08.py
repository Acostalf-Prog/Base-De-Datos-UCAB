"""
Genera db/manuel/09_manuel_f08_observatorio.sql.

El script SQL ejecuta en Oracle LAS MISMAS consultas que usa la aplicación (se copian de
bloque1/consultas.py, no se reescriben), de modo que si la consulta cambia, basta volver a generarlo:

    python tests/generar_09_f08.py
"""
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RAIZ))
from bloque1 import consultas as q  # noqa: E402

DESTINO = RAIZ.parent.parent / "db" / "manuel" / "09_manuel_f08_observatorio.sql"


def limpio(sql):
    """Sin líneas en blanco (SQL*Plus las toma como fin de sentencia) y terminada con «/»."""
    lineas = [ln.rstrip() for ln in sql.strip().splitlines() if ln.strip()]
    return "\n".join(lineas) + "\n/\n"


def captura(sql, columnas):
    """Consulta envolvente que guarda en variables de sustitución los valores indicados."""
    cols = ", ".join(f"{c} AS x_{a}" for c, a in columnas)
    definiciones = "".join(f"COLUMN x_{a} NEW_VALUE g_{a} NOPRINT\n" for _c, a in columnas)
    return definiciones + limpio(f"SELECT {cols} FROM (\n{sql.strip()}\n)")


def escenario(titulo, estado, municipio=None, parroquia=None, categoria=None, captura_ind=True, extra=""):
    def v(x):
        return "NULL" if x is None else "'" + x.replace("'", "''") + "'"
    out = [f"PROMPT\nPROMPT ############ {titulo} ############",
           f"EXEC :estado := {v(estado)}; :municipio := {v(municipio)}; :parroquia := {v(parroquia)}; :categoria := {v(categoria)}"]
    if captura_ind:
        out.append(captura(q.SQL_INDICADORES, (("hitos", "hitos"), ("rutas", "rutas"),
                                               ("incidencias", "inc"), ("rutas_afectadas", "ra"))))
    out.append("PROMPT --- Indicadores")
    out.append(limpio(q.SQL_INDICADORES))
    out.append("PROMPT --- Hitos por categoría y estado operativo")
    out.append(limpio(q.SQL_POR_CATEGORIA))
    out.append("PROMPT --- Brechas de oferta")
    out.append(limpio(q.SQL_BRECHAS))
    out.append("PROMPT --- Incidencias activas por severidad")
    out.append(limpio(q.SQL_INCIDENCIAS))
    out.append("PROMPT --- Detalle de hitos e institución responsable")
    out.append(limpio(q.SQL_HITOS_TERRITORIO))
    out.append(extra)
    return "\n".join(out)


CABECERA = """-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 09 · F-08 «Observatorio territorial de oferta e infraestructura»:
--             datos de demostración y verificación de las consultas (RC-08 / M-08)
-- Autoría: Manuel Enrique De Ponte
-- Gestor: Oracle Database Free (23ai) · Esquema de trabajo: RUTAS
--
-- Generado por tests/generar_09_f08.py: las consultas son IDÉNTICAS a las de la aplicación.
--
-- Cuándo: DESPUÉS de run_all.sql (necesita los datos de los tres bloques). Conectado como RUTAS:
--   docker exec -w /tmp/db_prueba -e NLS_LANG=.AL32UTF8 oracle-rutas sqlplus -s rutas/<clave>@//localhost:1521/FREEPDB1 "@manuel/09_manuel_f08_observatorio.sql"
--
-- Qué hace:
--   Parte A  Datos de demostración (re-ejecutables): vincula tres hitos con Elemento_afectable y les
--            registra una incidencia activa a cada uno. Sin ellos no habría incidencias sobre hitos
--            (los datos del Bloque 2 solo afectan vías y tramos) y no se vería la institución custodia.
--   Parte B  Ejecuta las cinco consultas del observatorio para varios territorios.
--   Parte C  Comprueba cada resultado contra un conteo independiente de las tablas (OK / FALLO).
--
-- NO forma parte de run_all.sql: los datos de la Parte A son solo para demostrar el observatorio.
-- Para quitarlos: reconstruir la base con run_all.sql.
-- =====================================================================
SET DEFINE ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF
SET VERIFY OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TRIMSPOOL ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

COLUMN nombre_categoria FORMAT A28
COLUMN brecha FORMAT A20
COLUMN elemento FORMAT A34
COLUMN custodia FORMAT A36
COLUMN nombre_hito FORMAT A40
COLUMN instituciones FORMAT A36
COLUMN nombre_estado FORMAT A16
COLUMN nombre_municipio FORMAT A22
COLUMN nombre_parroquia FORMAT A22
COLUMN estado_operativo FORMAT A26
COLUMN tipo FORMAT A8
COLUMN severidad FORMAT A9

VARIABLE estado VARCHAR2(60)
VARIABLE municipio VARCHAR2(100)
VARIABLE parroquia VARCHAR2(100)
VARIABLE categoria VARCHAR2(60)

-- ---------------------------------------------------------------------
-- PARTE A · Datos de demostración (hitos con incidencias activas)
-- ---------------------------------------------------------------------
PROMPT
PROMPT === Parte A: datos de demostración ===
BEGIN
  -- Limpieza (re-ejecutable)
  DELETE FROM incidencia WHERE narrativa LIKE '[F-08 demo]%';
  UPDATE hito SET id_elemento_afectable = NULL WHERE id_elemento_afectable IN (2301, 2302, 2303);
  DELETE FROM elemento_afectable WHERE id_elemento_afectable IN (2301, 2302, 2303);

  INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (2301);
  INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (2302);
  INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (2303);

  UPDATE hito SET id_elemento_afectable = 2301
   WHERE nombre_estado = 'Distrito Capital' AND nombre_municipio = 'Libertador'
     AND nombre_parroquia = 'Catedral' AND nombre_hito = 'Catedral de Caracas';
  UPDATE hito SET id_elemento_afectable = 2302
   WHERE nombre_estado = 'Carabobo' AND nombre_municipio = 'Puerto Cabello'
     AND nombre_parroquia = 'Bartolomé Salom' AND nombre_hito = 'Castillo Libertador de Puerto Cabello';
  UPDATE hito SET id_elemento_afectable = 2303
   WHERE nombre_estado = 'Sucre' AND nombre_municipio = 'Sucre'
     AND nombre_parroquia = 'Altagracia' AND nombre_hito = 'Castillo de San Antonio de la Eminencia';

  -- Incidencias activas, verificadas por un funcionario (RR-19). Reportante 3008 y funcionario del Bloque 3.
  INSERT INTO incidencia (estado, severidad, narrativa, fecha_hora_deteccion, fecha_estimada_resolucion,
                          id_elemento_afectable, id_reportante,
                          verificador_rif_institucion, verificador_nombre_funcionario)
  VALUES ('activa', 'media', '[F-08 demo] Filtraciones de agua en la nave lateral de la catedral.',
          TRUNC(SYSDATE) - 2, TRUNC(SYSDATE) + 14, 2301, 3008, 'G-20001234-1', 'Carlos Eduardo Mendoza');
  INSERT INTO incidencia (estado, severidad, narrativa, fecha_hora_deteccion, fecha_estimada_resolucion,
                          id_elemento_afectable, id_reportante,
                          verificador_rif_institucion, verificador_nombre_funcionario)
  VALUES ('activa', 'crítica', '[F-08 demo] Desprendimiento de revestimiento en el muro sur; zona acordonada.',
          TRUNC(SYSDATE) - 1, TRUNC(SYSDATE) + 30, 2302, 3008, 'G-20001234-1', 'Carlos Eduardo Mendoza');
  INSERT INTO incidencia (estado, severidad, narrativa, fecha_hora_deteccion, fecha_estimada_resolucion,
                          id_elemento_afectable, id_reportante,
                          verificador_rif_institucion, verificador_nombre_funcionario)
  VALUES ('activa', 'baja', '[F-08 demo] Obras de restauración con acceso parcial a la explanada.',
          TRUNC(SYSDATE) - 5, TRUNC(SYSDATE) + 60, 2303, 3008, 'G-20001234-1', 'Carlos Eduardo Mendoza');
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Datos de demostración cargados: 3 hitos con una incidencia activa cada uno.');
END;
/

PROMPT === Auditoría de integridad tras la Parte A (todas deben ser 0) ===
SELECT 'B1' AS bloque, COUNT(*) AS violaciones FROM v_b1_violaciones
UNION ALL
SELECT 'B2', COUNT(*) FROM v_b2_violaciones
/

-- ---------------------------------------------------------------------
-- PARTE B y C · Consultas del observatorio y su verificación
-- ---------------------------------------------------------------------
"""

# Comprobaciones: cada una compara lo que devolvió la consulta de la aplicación (variables de
# sustitución g_*) contra un conteo independiente escrito de otra forma.
PLSQL_BASE = """DECLARE
  v_ok PLS_INTEGER := 0; v_mal PLS_INTEGER := 0; v_esp NUMBER; v_txt VARCHAR2(4000);
  PROCEDURE comprobar(p_titulo VARCHAR2, p_obtenido NUMBER, p_esperado NUMBER) IS
  BEGIN
    IF p_obtenido = p_esperado THEN
      v_ok := v_ok + 1; DBMS_OUTPUT.PUT_LINE('OK     ' || p_titulo || ' = ' || p_obtenido);
    ELSE
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE('FALLO  ' || p_titulo || ': la consulta dio ' || p_obtenido || ' y el conteo independiente ' || p_esperado);
    END IF;
  END;
  PROCEDURE comprobar_txt(p_titulo VARCHAR2, p_obtenido VARCHAR2, p_esperado VARCHAR2) IS
  BEGIN
    IF p_obtenido = p_esperado OR (p_obtenido IS NULL AND p_esperado IS NULL) THEN
      v_ok := v_ok + 1; DBMS_OUTPUT.PUT_LINE('OK     ' || p_titulo || ' = ' || p_obtenido);
    ELSE
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE('FALLO  ' || p_titulo || ': la consulta dio [' || p_obtenido || '] y lo esperado era [' || p_esperado || ']');
    END IF;
  END;
BEGIN
{cuerpo}
  DBMS_OUTPUT.PUT_LINE('Resumen {nombre}: ' || v_ok || ' correctas, ' || v_mal || ' con fallo.');
END;
/
"""


def verificar(nombre, cuerpo):
    return "PROMPT --- Verificación contra conteos independientes\n" + PLSQL_BASE.format(nombre=nombre, cuerpo=cuerpo)


# --- Escenario 1: estado completo
COMPROBAR_DC = """  SELECT COUNT(*) INTO v_esp FROM hito WHERE nombre_estado = 'Distrito Capital';
  comprobar('Distrito Capital · hitos registrados', &g_hitos, v_esp);
  SELECT COUNT(*) INTO v_esp FROM ruta WHERE nombre_estado = 'Distrito Capital';
  comprobar('Distrito Capital · rutas con origen en el territorio', &g_rutas, v_esp);
  -- incidencias activas sobre hitos, vías o tramos del estado (formulación independiente, con IN)
  SELECT COUNT(*) INTO v_esp FROM incidencia i
   WHERE i.estado = 'activa'
     AND (i.id_elemento_afectable IN (SELECT id_elemento_afectable FROM hito WHERE nombre_estado = 'Distrito Capital')
       OR i.id_elemento_afectable IN (SELECT id_elemento_afectable FROM via WHERE nombre_estado = 'Distrito Capital')
       OR i.id_elemento_afectable IN (SELECT id_elemento_afectable FROM tramo_de_via WHERE nombre_estado = 'Distrito Capital'));
  comprobar('Distrito Capital · incidencias activas', &g_inc, v_esp);
  -- rutas del estado con al menos una incidencia activa en alguno de sus hitos, vías o tramos
  SELECT COUNT(*) INTO v_esp FROM ruta r
   WHERE r.nombre_estado = 'Distrito Capital'
     AND (EXISTS (SELECT 1 FROM compone c, hito h, incidencia i
                   WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio
                     AND c.nombre_ruta = r.nombre_ruta AND h.id_punto_de_ruta = c.id_punto_de_ruta
                     AND i.id_elemento_afectable = h.id_elemento_afectable AND i.estado = 'activa')
       OR EXISTS (SELECT 1 FROM se_despliega d, via v, incidencia i
                   WHERE d.ruta_nombre_estado = r.nombre_estado AND d.ruta_nombre_municipio = r.nombre_municipio
                     AND d.ruta_nombre_ruta = r.nombre_ruta AND v.nombre_estado = d.via_nombre_estado
                     AND v.nombre_municipio = d.via_nombre_municipio AND v.nombre_via = d.via_nombre_via
                     AND i.id_elemento_afectable = v.id_elemento_afectable AND i.estado = 'activa')
       OR EXISTS (SELECT 1 FROM se_despliega d, tramo_de_via t, incidencia i
                   WHERE d.ruta_nombre_estado = r.nombre_estado AND d.ruta_nombre_municipio = r.nombre_municipio
                     AND d.ruta_nombre_ruta = r.nombre_ruta AND t.nombre_estado = d.via_nombre_estado
                     AND t.nombre_municipio = d.via_nombre_municipio AND t.nombre_via = d.via_nombre_via
                     AND i.id_elemento_afectable = t.id_elemento_afectable AND i.estado = 'activa'));
  comprobar('Distrito Capital · rutas afectadas', &g_ra, v_esp);"""

COMPROBAR_PARROQUIA = """  SELECT COUNT(*) INTO v_esp FROM hito
   WHERE nombre_estado = 'Distrito Capital' AND nombre_municipio = 'Libertador' AND nombre_parroquia = 'Catedral';
  comprobar('Parroquia Catedral · hitos registrados', &g_hitos, v_esp);
  -- rutas cuya primera parada (orden 1, RR-11) es un hito de la parroquia
  SELECT COUNT(*) INTO v_esp FROM ruta r
   WHERE EXISTS (SELECT 1 FROM compone c, hito h
                  WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio
                    AND c.nombre_ruta = r.nombre_ruta AND c.orden = 1 AND h.id_punto_de_ruta = c.id_punto_de_ruta
                    AND h.nombre_estado = 'Distrito Capital' AND h.nombre_municipio = 'Libertador'
                    AND h.nombre_parroquia = 'Catedral');
  comprobar('Parroquia Catedral · rutas con origen (primera parada en la parroquia)', &g_rutas, v_esp);"""

COMPROBAR_CATEGORIA = """  SELECT COUNT(*) INTO v_esp FROM hito h
   WHERE h.nombre_estado = 'Distrito Capital'
     AND EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio
                    AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = 'Plaza');
  comprobar('Distrito Capital + categoría Plaza · hitos registrados', &g_hitos, v_esp);"""

COMPROBAR_PUERTO = """  SELECT COUNT(*) INTO v_esp FROM hito WHERE nombre_estado = 'Carabobo' AND nombre_municipio = 'Puerto Cabello';
  comprobar('Puerto Cabello · hitos registrados', &g_hitos, v_esp);
  comprobar('Puerto Cabello · incidencias activas (la del castillo, demostración)', &g_inc, 1);
  SELECT n.denominacion_oficial INTO v_txt
    FROM custodia u JOIN institucion n ON n.rif_institucion = u.rif_institucion
   WHERE u.nombre_estado = 'Carabobo' AND u.nombre_municipio = 'Puerto Cabello'
     AND u.nombre_parroquia = 'Bartolomé Salom' AND u.nombre_hito = 'Castillo Libertador de Puerto Cabello';
  comprobar_txt('Puerto Cabello · institución custodia del hito afectado', '&g_cust', v_txt);"""

PIE = """PROMPT
PROMPT === Fin del script 09 ===
PROMPT Si alguna línea dice FALLO, copie la salida completa y envíela a quien mantiene F-08.
PROMPT Para retirar los datos de demostración: reconstruya la base con run_all.sql.
"""


def generar():
    partes = [CABECERA]
    partes.append(escenario("Escenario 1: estado Distrito Capital", "Distrito Capital",
                            extra=verificar("escenario 1", COMPROBAR_DC)))
    partes.append(escenario("Escenario 2: parroquia Catedral (Libertador, Distrito Capital)", "Distrito Capital",
                            "Libertador", "Catedral", extra=verificar("escenario 2", COMPROBAR_PARROQUIA)))
    partes.append(escenario("Escenario 3: Distrito Capital con la categoría Plaza", "Distrito Capital",
                            categoria="Plaza", extra=verificar("escenario 3", COMPROBAR_CATEGORIA)))
    # Escenario 4: captura además la institución custodia de la incidencia sobre el hito
    cap = captura(q.SQL_INCIDENCIAS, (("custodia", "cust"),))
    esc4 = escenario("Escenario 4: municipio Puerto Cabello (incidencia sobre un hito con institución custodia)",
                     "Carabobo", "Puerto Cabello", extra="")
    esc4 = esc4.replace("PROMPT --- Indicadores", cap + "PROMPT --- Indicadores", 1)
    esc4 += "\n" + verificar("escenario 4", COMPROBAR_PUERTO)
    partes.append(esc4)
    partes.append(escenario("Escenario 5: estado Sucre (hito en restauración con incidencia baja)", "Sucre",
                            captura_ind=False))
    partes.append(PIE)
    texto = "\n".join(partes)
    assert "&" not in re.sub(r"&g_\w+", "", texto.split("-- PARTE A")[1]), "un «&» suelto activaría la sustitución de SQL*Plus"
    DESTINO.write_text(texto, encoding="utf-8")
    print(f"Generado {DESTINO} ({len(texto.splitlines())} líneas)")


generar()
