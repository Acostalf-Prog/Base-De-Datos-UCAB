-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script maestro · Ejecución integrada de DDL, FKs cruzadas, PL/SQL y datos
-- Autoría (dueño de run_all.sql): Pablo Morillo
--
-- Uso (conectado como RUTAS en FREEPDB1, desde cualquier directorio):
--   sqlplus -s rutas/<clave>@//localhost:1521/FREEPDB1 @db/run_all.sql
--
-- Orden según 00_CONVENCIONES_EQUIPO.md:
--   1. DDL por bloque (01 Manuel -> 02 Pablo -> 03 Alonso)
--   2. Claves foráneas cruzadas (90 Manuel -> 90 Pablo -> 90 Alonso)
--   3. PL/SQL por bloque (04 Manuel -> 04 Pablo -> 04 Alonso)
--   4. Datos de prueba (puntos reservados -> Bloque 1 -> Bloque 3 -> Bloque 2)
--
-- Nota sobre seguridad (scripts 06):
--   Según 00_CONVENCIONES_EQUIPO.md, los scripts 06_*_seguridad.sql se ejecutan
--   después como SYSTEM conectado a FREEPDB1 en el mismo orden:
--     1) @db/manuel/06_manuel_seguridad.sql
--     2) @db/pablo/06_pablo_seguridad.sql
--     3) @db/alonso/06_alonso_seguridad.sql
-- =====================================================================

SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT SQL.SQLCODE

PROMPT === [1/4] Creando tablas de los tres bloques ===
@@manuel/01_manuel_bloque1_ddl.sql
@@pablo/02_pablo_bloque2_ddl.sql
@@alonso/03_alonso_bloque3_ddl.sql

PROMPT === [2/4] Agregando claves foráneas cruzadas ===
@@manuel/90_manuel_fk_cruzadas.sql
@@pablo/90_pablo_fk_cruzadas.sql
@@alonso/90_alonso_fk_cruzadas.sql

PROMPT === [3/4] Compilando PL/SQL de los tres bloques ===
@@manuel/04_manuel_plsql.sql
@@pablo/04_pablo_plsql.sql
@@alonso/04_alonso_plsql.sql

PROMPT === [4/4] Cargando datos de prueba ===
@@pablo/05_pablo_puntos_hito.sql
@@manuel/05_manuel_datos.sql
@@alonso/05_alonso_datos.sql
@@manuel/05b_manuel_datos_ampliacion.sql
@@pablo/05_pablo_datos.sql
@@alonso/05c_alonso_promociones.sql
@@alonso/05d_alonso_datos_listados.sql
@@manuel/05d_manuel_recorridos_evaluaciones.sql
@@manuel/91_manuel_rr08_rr09.sql

PROMPT === Verificación rápida de auditoría de integridad ===
SELECT 'B1' AS bloque, COUNT(*) AS violaciones FROM v_b1_violaciones
UNION ALL
SELECT 'B2' AS bloque, COUNT(*) AS violaciones FROM v_b2_violaciones;

PROMPT Carga base finalizada. Ejecute los scripts 06_*_seguridad.sql como SYSTEM.
