-- =====================================================================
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

PROMPT
PROMPT ############ Escenario 1: estado Distrito Capital ############
EXEC :estado := 'Distrito Capital'; :municipio := NULL; :parroquia := NULL; :categoria := NULL
COLUMN x_hitos NEW_VALUE g_hitos NOPRINT
COLUMN x_rutas NEW_VALUE g_rutas NOPRINT
COLUMN x_inc NEW_VALUE g_inc NOPRINT
COLUMN x_ra NEW_VALUE g_ra NOPRINT
SELECT hitos AS x_hitos, rutas AS x_rutas, incidencias AS x_inc, rutas_afectadas AS x_ra FROM (
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT (SELECT COUNT(*) FROM hitos_t) AS hitos,
       (SELECT COUNT(*) FROM rutas_t) AS rutas,
       (SELECT COUNT(*) FROM inc) AS incidencias,
       (SELECT COUNT(*) FROM rutas_t rt
         WHERE EXISTS (SELECT 1
                         FROM ruta_elem re
                         JOIN incidencia i ON i.id_elemento_afectable = re.id_elem AND i.estado = 'activa'
                        WHERE re.nombre_estado = rt.nombre_estado
                          AND re.nombre_municipio = rt.nombre_municipio
                          AND re.nombre_ruta = rt.nombre_ruta)) AS rutas_afectadas
  FROM dual
)
/

PROMPT --- Indicadores
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT (SELECT COUNT(*) FROM hitos_t) AS hitos,
       (SELECT COUNT(*) FROM rutas_t) AS rutas,
       (SELECT COUNT(*) FROM inc) AS incidencias,
       (SELECT COUNT(*) FROM rutas_t rt
         WHERE EXISTS (SELECT 1
                         FROM ruta_elem re
                         JOIN incidencia i ON i.id_elemento_afectable = re.id_elem AND i.estado = 'activa'
                        WHERE re.nombre_estado = rt.nombre_estado
                          AND re.nombre_municipio = rt.nombre_municipio
                          AND re.nombre_ruta = rt.nombre_ruta)) AS rutas_afectadas
  FROM dual
/

PROMPT --- Hitos por categoría y estado operativo
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT c.nombre_categoria,
       COUNT(CASE WHEN h.estado_operativo = 'disponible' THEN 1 END) AS disponible,
       COUNT(CASE WHEN h.estado_operativo = 'en restauración' THEN 1 END) AS en_restauracion,
       COUNT(CASE WHEN h.estado_operativo = 'clausurado temporalmente' THEN 1 END) AS clausurado,
       COUNT(CASE WHEN h.estado_operativo = 'cerrado permanentemente' THEN 1 END) AS cerrado,
       COUNT(*) AS total
  FROM hitos_t h
  JOIN clasifica c ON c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito
 WHERE (:categoria IS NULL OR c.nombre_categoria = :categoria)
 GROUP BY c.nombre_categoria
 ORDER BY total DESC, c.nombre_categoria
/

PROMPT --- Brechas de oferta
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL  AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL  AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT nombre_categoria, n_hitos, n_rutas,
       CASE WHEN n_hitos = 0 AND n_rutas = 0 THEN 'Sin hitos ni rutas'
            WHEN n_rutas = 0 THEN 'Sin rutas'
            ELSE 'Sin hitos' END AS brecha
  FROM (SELECT k.nombre_categoria,
               (SELECT COUNT(*) FROM hitos_t h
                 WHERE EXISTS (SELECT 1 FROM clasifica c
                                WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = k.nombre_categoria)) AS n_hitos,
               (SELECT COUNT(*) FROM rutas_t r
                 WHERE EXISTS (SELECT 1 FROM tematiza t
                                WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = k.nombre_categoria)) AS n_rutas
          FROM categoria k
         WHERE (:categoria IS NULL OR k.nombre_categoria = :categoria))
 WHERE n_hitos = 0 OR n_rutas = 0
 ORDER BY CASE WHEN n_hitos = 0 AND n_rutas = 0 THEN 0 WHEN n_rutas = 0 THEN 1 ELSE 2 END, nombre_categoria
/

PROMPT --- Incidencias activas por severidad
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion,
       e.tipo, e.elemento, e.nombre_municipio, e.nombre_parroquia,
       (SELECT LISTAGG(n.denominacion_oficial, '; ') WITHIN GROUP (ORDER BY n.denominacion_oficial)
          FROM custodia u
          JOIN institucion n ON n.rif_institucion = u.rif_institucion
         WHERE e.tipo = 'hito'
           AND u.nombre_estado = e.nombre_estado AND u.nombre_municipio = e.nombre_municipio
           AND u.nombre_parroquia = e.nombre_parroquia AND u.nombre_hito = e.nombre_hito) AS custodia,
       (SELECT COUNT(*) FROM ruta_elem re WHERE re.id_elem = i.id_elemento_afectable) AS n_rutas,
       (SELECT LISTAGG(re.nombre_ruta || ' (' || re.nombre_municipio || ')', '; ')
                 WITHIN GROUP (ORDER BY re.nombre_ruta)
          FROM ruta_elem re WHERE re.id_elem = i.id_elemento_afectable) AS rutas
  FROM inc i
  JOIN elem_t e ON e.id_elem = i.id_elemento_afectable
 ORDER BY CASE i.severidad WHEN 'baja' THEN 3 WHEN 'media' THEN 2 ELSE 1 END,
          i.fecha_estimada_resolucion, i.numero_reporte
/

PROMPT --- Detalle de hitos e institución responsable
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito, h.estado_operativo,
       (SELECT LISTAGG(n.denominacion_oficial, '; ') WITHIN GROUP (ORDER BY n.denominacion_oficial)
          FROM custodia u
          JOIN institucion n ON n.rif_institucion = u.rif_institucion
         WHERE u.nombre_estado = h.nombre_estado AND u.nombre_municipio = h.nombre_municipio AND u.nombre_parroquia = h.nombre_parroquia AND u.nombre_hito = h.nombre_hito) AS instituciones
  FROM hitos_t h
 ORDER BY h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
 FETCH FIRST 500 ROWS ONLY
/

PROMPT --- Verificación contra conteos independientes
DECLARE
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
  SELECT COUNT(*) INTO v_esp FROM hito WHERE nombre_estado = 'Distrito Capital';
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
  comprobar('Distrito Capital · rutas afectadas', &g_ra, v_esp);
  DBMS_OUTPUT.PUT_LINE('Resumen escenario 1: ' || v_ok || ' correctas, ' || v_mal || ' con fallo.');
END;
/

PROMPT
PROMPT ############ Escenario 2: parroquia Catedral (Libertador, Distrito Capital) ############
EXEC :estado := 'Distrito Capital'; :municipio := 'Libertador'; :parroquia := 'Catedral'; :categoria := NULL
COLUMN x_hitos NEW_VALUE g_hitos NOPRINT
COLUMN x_rutas NEW_VALUE g_rutas NOPRINT
COLUMN x_inc NEW_VALUE g_inc NOPRINT
COLUMN x_ra NEW_VALUE g_ra NOPRINT
SELECT hitos AS x_hitos, rutas AS x_rutas, incidencias AS x_inc, rutas_afectadas AS x_ra FROM (
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT (SELECT COUNT(*) FROM hitos_t) AS hitos,
       (SELECT COUNT(*) FROM rutas_t) AS rutas,
       (SELECT COUNT(*) FROM inc) AS incidencias,
       (SELECT COUNT(*) FROM rutas_t rt
         WHERE EXISTS (SELECT 1
                         FROM ruta_elem re
                         JOIN incidencia i ON i.id_elemento_afectable = re.id_elem AND i.estado = 'activa'
                        WHERE re.nombre_estado = rt.nombre_estado
                          AND re.nombre_municipio = rt.nombre_municipio
                          AND re.nombre_ruta = rt.nombre_ruta)) AS rutas_afectadas
  FROM dual
)
/

PROMPT --- Indicadores
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT (SELECT COUNT(*) FROM hitos_t) AS hitos,
       (SELECT COUNT(*) FROM rutas_t) AS rutas,
       (SELECT COUNT(*) FROM inc) AS incidencias,
       (SELECT COUNT(*) FROM rutas_t rt
         WHERE EXISTS (SELECT 1
                         FROM ruta_elem re
                         JOIN incidencia i ON i.id_elemento_afectable = re.id_elem AND i.estado = 'activa'
                        WHERE re.nombre_estado = rt.nombre_estado
                          AND re.nombre_municipio = rt.nombre_municipio
                          AND re.nombre_ruta = rt.nombre_ruta)) AS rutas_afectadas
  FROM dual
/

PROMPT --- Hitos por categoría y estado operativo
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT c.nombre_categoria,
       COUNT(CASE WHEN h.estado_operativo = 'disponible' THEN 1 END) AS disponible,
       COUNT(CASE WHEN h.estado_operativo = 'en restauración' THEN 1 END) AS en_restauracion,
       COUNT(CASE WHEN h.estado_operativo = 'clausurado temporalmente' THEN 1 END) AS clausurado,
       COUNT(CASE WHEN h.estado_operativo = 'cerrado permanentemente' THEN 1 END) AS cerrado,
       COUNT(*) AS total
  FROM hitos_t h
  JOIN clasifica c ON c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito
 WHERE (:categoria IS NULL OR c.nombre_categoria = :categoria)
 GROUP BY c.nombre_categoria
 ORDER BY total DESC, c.nombre_categoria
/

PROMPT --- Brechas de oferta
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL  AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL  AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT nombre_categoria, n_hitos, n_rutas,
       CASE WHEN n_hitos = 0 AND n_rutas = 0 THEN 'Sin hitos ni rutas'
            WHEN n_rutas = 0 THEN 'Sin rutas'
            ELSE 'Sin hitos' END AS brecha
  FROM (SELECT k.nombre_categoria,
               (SELECT COUNT(*) FROM hitos_t h
                 WHERE EXISTS (SELECT 1 FROM clasifica c
                                WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = k.nombre_categoria)) AS n_hitos,
               (SELECT COUNT(*) FROM rutas_t r
                 WHERE EXISTS (SELECT 1 FROM tematiza t
                                WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = k.nombre_categoria)) AS n_rutas
          FROM categoria k
         WHERE (:categoria IS NULL OR k.nombre_categoria = :categoria))
 WHERE n_hitos = 0 OR n_rutas = 0
 ORDER BY CASE WHEN n_hitos = 0 AND n_rutas = 0 THEN 0 WHEN n_rutas = 0 THEN 1 ELSE 2 END, nombre_categoria
/

PROMPT --- Incidencias activas por severidad
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion,
       e.tipo, e.elemento, e.nombre_municipio, e.nombre_parroquia,
       (SELECT LISTAGG(n.denominacion_oficial, '; ') WITHIN GROUP (ORDER BY n.denominacion_oficial)
          FROM custodia u
          JOIN institucion n ON n.rif_institucion = u.rif_institucion
         WHERE e.tipo = 'hito'
           AND u.nombre_estado = e.nombre_estado AND u.nombre_municipio = e.nombre_municipio
           AND u.nombre_parroquia = e.nombre_parroquia AND u.nombre_hito = e.nombre_hito) AS custodia,
       (SELECT COUNT(*) FROM ruta_elem re WHERE re.id_elem = i.id_elemento_afectable) AS n_rutas,
       (SELECT LISTAGG(re.nombre_ruta || ' (' || re.nombre_municipio || ')', '; ')
                 WITHIN GROUP (ORDER BY re.nombre_ruta)
          FROM ruta_elem re WHERE re.id_elem = i.id_elemento_afectable) AS rutas
  FROM inc i
  JOIN elem_t e ON e.id_elem = i.id_elemento_afectable
 ORDER BY CASE i.severidad WHEN 'baja' THEN 3 WHEN 'media' THEN 2 ELSE 1 END,
          i.fecha_estimada_resolucion, i.numero_reporte
/

PROMPT --- Detalle de hitos e institución responsable
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito, h.estado_operativo,
       (SELECT LISTAGG(n.denominacion_oficial, '; ') WITHIN GROUP (ORDER BY n.denominacion_oficial)
          FROM custodia u
          JOIN institucion n ON n.rif_institucion = u.rif_institucion
         WHERE u.nombre_estado = h.nombre_estado AND u.nombre_municipio = h.nombre_municipio AND u.nombre_parroquia = h.nombre_parroquia AND u.nombre_hito = h.nombre_hito) AS instituciones
  FROM hitos_t h
 ORDER BY h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
 FETCH FIRST 500 ROWS ONLY
/

PROMPT --- Verificación contra conteos independientes
DECLARE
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
  SELECT COUNT(*) INTO v_esp FROM hito
   WHERE nombre_estado = 'Distrito Capital' AND nombre_municipio = 'Libertador' AND nombre_parroquia = 'Catedral';
  comprobar('Parroquia Catedral · hitos registrados', &g_hitos, v_esp);
  -- rutas cuya primera parada (orden 1, RR-11) es un hito de la parroquia
  SELECT COUNT(*) INTO v_esp FROM ruta r
   WHERE EXISTS (SELECT 1 FROM compone c, hito h
                  WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio
                    AND c.nombre_ruta = r.nombre_ruta AND c.orden = 1 AND h.id_punto_de_ruta = c.id_punto_de_ruta
                    AND h.nombre_estado = 'Distrito Capital' AND h.nombre_municipio = 'Libertador'
                    AND h.nombre_parroquia = 'Catedral');
  comprobar('Parroquia Catedral · rutas con origen (primera parada en la parroquia)', &g_rutas, v_esp);
  DBMS_OUTPUT.PUT_LINE('Resumen escenario 2: ' || v_ok || ' correctas, ' || v_mal || ' con fallo.');
END;
/

PROMPT
PROMPT ############ Escenario 3: Distrito Capital con la categoría Plaza ############
EXEC :estado := 'Distrito Capital'; :municipio := NULL; :parroquia := NULL; :categoria := 'Plaza'
COLUMN x_hitos NEW_VALUE g_hitos NOPRINT
COLUMN x_rutas NEW_VALUE g_rutas NOPRINT
COLUMN x_inc NEW_VALUE g_inc NOPRINT
COLUMN x_ra NEW_VALUE g_ra NOPRINT
SELECT hitos AS x_hitos, rutas AS x_rutas, incidencias AS x_inc, rutas_afectadas AS x_ra FROM (
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT (SELECT COUNT(*) FROM hitos_t) AS hitos,
       (SELECT COUNT(*) FROM rutas_t) AS rutas,
       (SELECT COUNT(*) FROM inc) AS incidencias,
       (SELECT COUNT(*) FROM rutas_t rt
         WHERE EXISTS (SELECT 1
                         FROM ruta_elem re
                         JOIN incidencia i ON i.id_elemento_afectable = re.id_elem AND i.estado = 'activa'
                        WHERE re.nombre_estado = rt.nombre_estado
                          AND re.nombre_municipio = rt.nombre_municipio
                          AND re.nombre_ruta = rt.nombre_ruta)) AS rutas_afectadas
  FROM dual
)
/

PROMPT --- Indicadores
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT (SELECT COUNT(*) FROM hitos_t) AS hitos,
       (SELECT COUNT(*) FROM rutas_t) AS rutas,
       (SELECT COUNT(*) FROM inc) AS incidencias,
       (SELECT COUNT(*) FROM rutas_t rt
         WHERE EXISTS (SELECT 1
                         FROM ruta_elem re
                         JOIN incidencia i ON i.id_elemento_afectable = re.id_elem AND i.estado = 'activa'
                        WHERE re.nombre_estado = rt.nombre_estado
                          AND re.nombre_municipio = rt.nombre_municipio
                          AND re.nombre_ruta = rt.nombre_ruta)) AS rutas_afectadas
  FROM dual
/

PROMPT --- Hitos por categoría y estado operativo
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT c.nombre_categoria,
       COUNT(CASE WHEN h.estado_operativo = 'disponible' THEN 1 END) AS disponible,
       COUNT(CASE WHEN h.estado_operativo = 'en restauración' THEN 1 END) AS en_restauracion,
       COUNT(CASE WHEN h.estado_operativo = 'clausurado temporalmente' THEN 1 END) AS clausurado,
       COUNT(CASE WHEN h.estado_operativo = 'cerrado permanentemente' THEN 1 END) AS cerrado,
       COUNT(*) AS total
  FROM hitos_t h
  JOIN clasifica c ON c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito
 WHERE (:categoria IS NULL OR c.nombre_categoria = :categoria)
 GROUP BY c.nombre_categoria
 ORDER BY total DESC, c.nombre_categoria
/

PROMPT --- Brechas de oferta
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL  AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL  AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT nombre_categoria, n_hitos, n_rutas,
       CASE WHEN n_hitos = 0 AND n_rutas = 0 THEN 'Sin hitos ni rutas'
            WHEN n_rutas = 0 THEN 'Sin rutas'
            ELSE 'Sin hitos' END AS brecha
  FROM (SELECT k.nombre_categoria,
               (SELECT COUNT(*) FROM hitos_t h
                 WHERE EXISTS (SELECT 1 FROM clasifica c
                                WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = k.nombre_categoria)) AS n_hitos,
               (SELECT COUNT(*) FROM rutas_t r
                 WHERE EXISTS (SELECT 1 FROM tematiza t
                                WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = k.nombre_categoria)) AS n_rutas
          FROM categoria k
         WHERE (:categoria IS NULL OR k.nombre_categoria = :categoria))
 WHERE n_hitos = 0 OR n_rutas = 0
 ORDER BY CASE WHEN n_hitos = 0 AND n_rutas = 0 THEN 0 WHEN n_rutas = 0 THEN 1 ELSE 2 END, nombre_categoria
/

PROMPT --- Incidencias activas por severidad
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion,
       e.tipo, e.elemento, e.nombre_municipio, e.nombre_parroquia,
       (SELECT LISTAGG(n.denominacion_oficial, '; ') WITHIN GROUP (ORDER BY n.denominacion_oficial)
          FROM custodia u
          JOIN institucion n ON n.rif_institucion = u.rif_institucion
         WHERE e.tipo = 'hito'
           AND u.nombre_estado = e.nombre_estado AND u.nombre_municipio = e.nombre_municipio
           AND u.nombre_parroquia = e.nombre_parroquia AND u.nombre_hito = e.nombre_hito) AS custodia,
       (SELECT COUNT(*) FROM ruta_elem re WHERE re.id_elem = i.id_elemento_afectable) AS n_rutas,
       (SELECT LISTAGG(re.nombre_ruta || ' (' || re.nombre_municipio || ')', '; ')
                 WITHIN GROUP (ORDER BY re.nombre_ruta)
          FROM ruta_elem re WHERE re.id_elem = i.id_elemento_afectable) AS rutas
  FROM inc i
  JOIN elem_t e ON e.id_elem = i.id_elemento_afectable
 ORDER BY CASE i.severidad WHEN 'baja' THEN 3 WHEN 'media' THEN 2 ELSE 1 END,
          i.fecha_estimada_resolucion, i.numero_reporte
/

PROMPT --- Detalle de hitos e institución responsable
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito, h.estado_operativo,
       (SELECT LISTAGG(n.denominacion_oficial, '; ') WITHIN GROUP (ORDER BY n.denominacion_oficial)
          FROM custodia u
          JOIN institucion n ON n.rif_institucion = u.rif_institucion
         WHERE u.nombre_estado = h.nombre_estado AND u.nombre_municipio = h.nombre_municipio AND u.nombre_parroquia = h.nombre_parroquia AND u.nombre_hito = h.nombre_hito) AS instituciones
  FROM hitos_t h
 ORDER BY h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
 FETCH FIRST 500 ROWS ONLY
/

PROMPT --- Verificación contra conteos independientes
DECLARE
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
  SELECT COUNT(*) INTO v_esp FROM hito h
   WHERE h.nombre_estado = 'Distrito Capital'
     AND EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio
                    AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = 'Plaza');
  comprobar('Distrito Capital + categoría Plaza · hitos registrados', &g_hitos, v_esp);
  DBMS_OUTPUT.PUT_LINE('Resumen escenario 3: ' || v_ok || ' correctas, ' || v_mal || ' con fallo.');
END;
/

PROMPT
PROMPT ############ Escenario 4: municipio Puerto Cabello (incidencia sobre un hito con institución custodia) ############
EXEC :estado := 'Carabobo'; :municipio := 'Puerto Cabello'; :parroquia := NULL; :categoria := NULL
COLUMN x_hitos NEW_VALUE g_hitos NOPRINT
COLUMN x_rutas NEW_VALUE g_rutas NOPRINT
COLUMN x_inc NEW_VALUE g_inc NOPRINT
COLUMN x_ra NEW_VALUE g_ra NOPRINT
SELECT hitos AS x_hitos, rutas AS x_rutas, incidencias AS x_inc, rutas_afectadas AS x_ra FROM (
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT (SELECT COUNT(*) FROM hitos_t) AS hitos,
       (SELECT COUNT(*) FROM rutas_t) AS rutas,
       (SELECT COUNT(*) FROM inc) AS incidencias,
       (SELECT COUNT(*) FROM rutas_t rt
         WHERE EXISTS (SELECT 1
                         FROM ruta_elem re
                         JOIN incidencia i ON i.id_elemento_afectable = re.id_elem AND i.estado = 'activa'
                        WHERE re.nombre_estado = rt.nombre_estado
                          AND re.nombre_municipio = rt.nombre_municipio
                          AND re.nombre_ruta = rt.nombre_ruta)) AS rutas_afectadas
  FROM dual
)
/

COLUMN x_cust NEW_VALUE g_cust NOPRINT
SELECT custodia AS x_cust FROM (
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion,
       e.tipo, e.elemento, e.nombre_municipio, e.nombre_parroquia,
       (SELECT LISTAGG(n.denominacion_oficial, '; ') WITHIN GROUP (ORDER BY n.denominacion_oficial)
          FROM custodia u
          JOIN institucion n ON n.rif_institucion = u.rif_institucion
         WHERE e.tipo = 'hito'
           AND u.nombre_estado = e.nombre_estado AND u.nombre_municipio = e.nombre_municipio
           AND u.nombre_parroquia = e.nombre_parroquia AND u.nombre_hito = e.nombre_hito) AS custodia,
       (SELECT COUNT(*) FROM ruta_elem re WHERE re.id_elem = i.id_elemento_afectable) AS n_rutas,
       (SELECT LISTAGG(re.nombre_ruta || ' (' || re.nombre_municipio || ')', '; ')
                 WITHIN GROUP (ORDER BY re.nombre_ruta)
          FROM ruta_elem re WHERE re.id_elem = i.id_elemento_afectable) AS rutas
  FROM inc i
  JOIN elem_t e ON e.id_elem = i.id_elemento_afectable
 ORDER BY CASE i.severidad WHEN 'baja' THEN 3 WHEN 'media' THEN 2 ELSE 1 END,
          i.fecha_estimada_resolucion, i.numero_reporte
)
/
PROMPT --- Indicadores
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT (SELECT COUNT(*) FROM hitos_t) AS hitos,
       (SELECT COUNT(*) FROM rutas_t) AS rutas,
       (SELECT COUNT(*) FROM inc) AS incidencias,
       (SELECT COUNT(*) FROM rutas_t rt
         WHERE EXISTS (SELECT 1
                         FROM ruta_elem re
                         JOIN incidencia i ON i.id_elemento_afectable = re.id_elem AND i.estado = 'activa'
                        WHERE re.nombre_estado = rt.nombre_estado
                          AND re.nombre_municipio = rt.nombre_municipio
                          AND re.nombre_ruta = rt.nombre_ruta)) AS rutas_afectadas
  FROM dual
/

PROMPT --- Hitos por categoría y estado operativo
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT c.nombre_categoria,
       COUNT(CASE WHEN h.estado_operativo = 'disponible' THEN 1 END) AS disponible,
       COUNT(CASE WHEN h.estado_operativo = 'en restauración' THEN 1 END) AS en_restauracion,
       COUNT(CASE WHEN h.estado_operativo = 'clausurado temporalmente' THEN 1 END) AS clausurado,
       COUNT(CASE WHEN h.estado_operativo = 'cerrado permanentemente' THEN 1 END) AS cerrado,
       COUNT(*) AS total
  FROM hitos_t h
  JOIN clasifica c ON c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito
 WHERE (:categoria IS NULL OR c.nombre_categoria = :categoria)
 GROUP BY c.nombre_categoria
 ORDER BY total DESC, c.nombre_categoria
/

PROMPT --- Brechas de oferta
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL  AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL  AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT nombre_categoria, n_hitos, n_rutas,
       CASE WHEN n_hitos = 0 AND n_rutas = 0 THEN 'Sin hitos ni rutas'
            WHEN n_rutas = 0 THEN 'Sin rutas'
            ELSE 'Sin hitos' END AS brecha
  FROM (SELECT k.nombre_categoria,
               (SELECT COUNT(*) FROM hitos_t h
                 WHERE EXISTS (SELECT 1 FROM clasifica c
                                WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = k.nombre_categoria)) AS n_hitos,
               (SELECT COUNT(*) FROM rutas_t r
                 WHERE EXISTS (SELECT 1 FROM tematiza t
                                WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = k.nombre_categoria)) AS n_rutas
          FROM categoria k
         WHERE (:categoria IS NULL OR k.nombre_categoria = :categoria))
 WHERE n_hitos = 0 OR n_rutas = 0
 ORDER BY CASE WHEN n_hitos = 0 AND n_rutas = 0 THEN 0 WHEN n_rutas = 0 THEN 1 ELSE 2 END, nombre_categoria
/

PROMPT --- Incidencias activas por severidad
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion,
       e.tipo, e.elemento, e.nombre_municipio, e.nombre_parroquia,
       (SELECT LISTAGG(n.denominacion_oficial, '; ') WITHIN GROUP (ORDER BY n.denominacion_oficial)
          FROM custodia u
          JOIN institucion n ON n.rif_institucion = u.rif_institucion
         WHERE e.tipo = 'hito'
           AND u.nombre_estado = e.nombre_estado AND u.nombre_municipio = e.nombre_municipio
           AND u.nombre_parroquia = e.nombre_parroquia AND u.nombre_hito = e.nombre_hito) AS custodia,
       (SELECT COUNT(*) FROM ruta_elem re WHERE re.id_elem = i.id_elemento_afectable) AS n_rutas,
       (SELECT LISTAGG(re.nombre_ruta || ' (' || re.nombre_municipio || ')', '; ')
                 WITHIN GROUP (ORDER BY re.nombre_ruta)
          FROM ruta_elem re WHERE re.id_elem = i.id_elemento_afectable) AS rutas
  FROM inc i
  JOIN elem_t e ON e.id_elem = i.id_elemento_afectable
 ORDER BY CASE i.severidad WHEN 'baja' THEN 3 WHEN 'media' THEN 2 ELSE 1 END,
          i.fecha_estimada_resolucion, i.numero_reporte
/

PROMPT --- Detalle de hitos e institución responsable
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito, h.estado_operativo,
       (SELECT LISTAGG(n.denominacion_oficial, '; ') WITHIN GROUP (ORDER BY n.denominacion_oficial)
          FROM custodia u
          JOIN institucion n ON n.rif_institucion = u.rif_institucion
         WHERE u.nombre_estado = h.nombre_estado AND u.nombre_municipio = h.nombre_municipio AND u.nombre_parroquia = h.nombre_parroquia AND u.nombre_hito = h.nombre_hito) AS instituciones
  FROM hitos_t h
 ORDER BY h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
 FETCH FIRST 500 ROWS ONLY
/


PROMPT --- Verificación contra conteos independientes
DECLARE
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
  SELECT COUNT(*) INTO v_esp FROM hito WHERE nombre_estado = 'Carabobo' AND nombre_municipio = 'Puerto Cabello';
  comprobar('Puerto Cabello · hitos registrados', &g_hitos, v_esp);
  comprobar('Puerto Cabello · incidencias activas (la del castillo, demostración)', &g_inc, 1);
  SELECT n.denominacion_oficial INTO v_txt
    FROM custodia u JOIN institucion n ON n.rif_institucion = u.rif_institucion
   WHERE u.nombre_estado = 'Carabobo' AND u.nombre_municipio = 'Puerto Cabello'
     AND u.nombre_parroquia = 'Bartolomé Salom' AND u.nombre_hito = 'Castillo Libertador de Puerto Cabello';
  comprobar_txt('Puerto Cabello · institución custodia del hito afectado', '&g_cust', v_txt);
  DBMS_OUTPUT.PUT_LINE('Resumen escenario 4: ' || v_ok || ' correctas, ' || v_mal || ' con fallo.');
END;
/

PROMPT
PROMPT ############ Escenario 5: estado Sucre (hito en restauración con incidencia baja) ############
EXEC :estado := 'Sucre'; :municipio := NULL; :parroquia := NULL; :categoria := NULL
PROMPT --- Indicadores
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT (SELECT COUNT(*) FROM hitos_t) AS hitos,
       (SELECT COUNT(*) FROM rutas_t) AS rutas,
       (SELECT COUNT(*) FROM inc) AS incidencias,
       (SELECT COUNT(*) FROM rutas_t rt
         WHERE EXISTS (SELECT 1
                         FROM ruta_elem re
                         JOIN incidencia i ON i.id_elemento_afectable = re.id_elem AND i.estado = 'activa'
                        WHERE re.nombre_estado = rt.nombre_estado
                          AND re.nombre_municipio = rt.nombre_municipio
                          AND re.nombre_ruta = rt.nombre_ruta)) AS rutas_afectadas
  FROM dual
/

PROMPT --- Hitos por categoría y estado operativo
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT c.nombre_categoria,
       COUNT(CASE WHEN h.estado_operativo = 'disponible' THEN 1 END) AS disponible,
       COUNT(CASE WHEN h.estado_operativo = 'en restauración' THEN 1 END) AS en_restauracion,
       COUNT(CASE WHEN h.estado_operativo = 'clausurado temporalmente' THEN 1 END) AS clausurado,
       COUNT(CASE WHEN h.estado_operativo = 'cerrado permanentemente' THEN 1 END) AS cerrado,
       COUNT(*) AS total
  FROM hitos_t h
  JOIN clasifica c ON c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito
 WHERE (:categoria IS NULL OR c.nombre_categoria = :categoria)
 GROUP BY c.nombre_categoria
 ORDER BY total DESC, c.nombre_categoria
/

PROMPT --- Brechas de oferta
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL  AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL  AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT nombre_categoria, n_hitos, n_rutas,
       CASE WHEN n_hitos = 0 AND n_rutas = 0 THEN 'Sin hitos ni rutas'
            WHEN n_rutas = 0 THEN 'Sin rutas'
            ELSE 'Sin hitos' END AS brecha
  FROM (SELECT k.nombre_categoria,
               (SELECT COUNT(*) FROM hitos_t h
                 WHERE EXISTS (SELECT 1 FROM clasifica c
                                WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = k.nombre_categoria)) AS n_hitos,
               (SELECT COUNT(*) FROM rutas_t r
                 WHERE EXISTS (SELECT 1 FROM tematiza t
                                WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = k.nombre_categoria)) AS n_rutas
          FROM categoria k
         WHERE (:categoria IS NULL OR k.nombre_categoria = :categoria))
 WHERE n_hitos = 0 OR n_rutas = 0
 ORDER BY CASE WHEN n_hitos = 0 AND n_rutas = 0 THEN 0 WHEN n_rutas = 0 THEN 1 ELSE 2 END, nombre_categoria
/

PROMPT --- Incidencias activas por severidad
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion,
       e.tipo, e.elemento, e.nombre_municipio, e.nombre_parroquia,
       (SELECT LISTAGG(n.denominacion_oficial, '; ') WITHIN GROUP (ORDER BY n.denominacion_oficial)
          FROM custodia u
          JOIN institucion n ON n.rif_institucion = u.rif_institucion
         WHERE e.tipo = 'hito'
           AND u.nombre_estado = e.nombre_estado AND u.nombre_municipio = e.nombre_municipio
           AND u.nombre_parroquia = e.nombre_parroquia AND u.nombre_hito = e.nombre_hito) AS custodia,
       (SELECT COUNT(*) FROM ruta_elem re WHERE re.id_elem = i.id_elemento_afectable) AS n_rutas,
       (SELECT LISTAGG(re.nombre_ruta || ' (' || re.nombre_municipio || ')', '; ')
                 WITHIN GROUP (ORDER BY re.nombre_ruta)
          FROM ruta_elem re WHERE re.id_elem = i.id_elemento_afectable) AS rutas
  FROM inc i
  JOIN elem_t e ON e.id_elem = i.id_elemento_afectable
 ORDER BY CASE i.severidad WHEN 'baja' THEN 3 WHEN 'media' THEN 2 ELSE 1 END,
          i.fecha_estimada_resolucion, i.numero_reporte
/

PROMPT --- Detalle de hitos e institución responsable
WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE c.nombre_estado = h.nombre_estado AND c.nombre_municipio = h.nombre_municipio AND c.nombre_parroquia = h.nombre_parroquia AND c.nombre_hito = h.nombre_hito AND c.nombre_categoria = :categoria))
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE c.nombre_estado = r.nombre_estado AND c.nombre_municipio = r.nombre_municipio AND c.nombre_ruta = r.nombre_ruta
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE c2.nombre_estado = r.nombre_estado AND c2.nombre_municipio = r.nombre_municipio AND c2.nombre_ruta = r.nombre_ruta)
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado = r.nombre_estado AND t.nombre_municipio = r.nombre_municipio AND t.nombre_ruta = r.nombre_ruta AND t.nombre_categoria = :categoria))
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND v.nombre_estado = :estado
             AND (:municipio IS NULL OR v.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = v.nombre_estado
                          AND d.via_nombre_municipio = v.nombre_municipio
                          AND d.via_nombre_via = v.nombre_via))
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND (
            (:parroquia IS NULL AND :categoria IS NULL AND t.nombre_estado = :estado
             AND (:municipio IS NULL OR t.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = t.nombre_estado
                          AND d.via_nombre_municipio = t.nombre_municipio
                          AND d.via_nombre_via = t.nombre_via))
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)
SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito, h.estado_operativo,
       (SELECT LISTAGG(n.denominacion_oficial, '; ') WITHIN GROUP (ORDER BY n.denominacion_oficial)
          FROM custodia u
          JOIN institucion n ON n.rif_institucion = u.rif_institucion
         WHERE u.nombre_estado = h.nombre_estado AND u.nombre_municipio = h.nombre_municipio AND u.nombre_parroquia = h.nombre_parroquia AND u.nombre_hito = h.nombre_hito) AS instituciones
  FROM hitos_t h
 ORDER BY h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
 FETCH FIRST 500 ROWS ONLY
/


PROMPT
PROMPT === Fin del script 09 ===
PROMPT Si alguna línea dice FALLO, copie la salida completa y envíela a quien mantiene F-08.
PROMPT Para retirar los datos de demostración: reconstruya la base con run_all.sql.
