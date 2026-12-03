-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 06 · Seguridad lógica del Bloque 1 «Territorio, lugares y realidad aumentada»
-- Autoría: Manuel Enrique De Ponte
-- Gestor: Oracle Database Free (23ai) · Esquema de trabajo: RUTAS
--
-- Quién lo ejecuta: el ADMINISTRADOR de la base (usuario SYSTEM) conectado a FREEPDB1,
--   porque crear roles y cuentas exige privilegios que el esquema RUTAS no tiene.
--   Ejemplo (desde la terminal, con el contenedor oracle-rutas):
--     docker exec -e NLS_LANG=.AL32UTF8 oracle-rutas sqlplus -s system/<clave_admin>@//localhost:1521/FREEPDB1 "@/tmp/06.sql"
-- Cuándo: DESPUÉS de los scripts 01, 04 y 05 (los objetos deben existir). Re-ejecutable.
--
-- Diseño (principio de mínimo privilegio):
--   Rol ROL_VISITANTE      consulta los datos públicos del Bloque 1 y no modifica nada.
--   Rol ROL_INSTITUCION    gestiona el patrimonio: eventos, anclajes de realidad aumentada,
--                          custodia, estado operativo y coordenadas del hito, y las
--                          operaciones del paquete PKG_HITO (alta, baja, horarios, categorías).
--   Rol ROL_ENTE_TURISMO   consulta todo el Bloque 1 (incluida la custodia y la auditoría),
--                          sin modificar nada.
--   Cuentas APP_*          las usa la aplicación web según el actor que inició sesión.
--                          Una cuenta sin privilegio sobre un objeto no puede tocarlo, aunque
--                          la aplicación tuviera un error: la base se protege sola.
--
--   Por qué el libre acceso y las categorías no se modifican con UPDATE/DELETE directo:
--   RR-02 y RR-33 se cumplen al operar por PKG_HITO (que corre con los derechos del dueño
--   del esquema). Por eso ROL_INSTITUCION recibe EXECUTE sobre el paquete y NO recibe
--   UPDATE sobre la columna libre_acceso ni DELETE sobre horarios y categorías.
--
-- Convención con el resto del equipo: los roles se crean con IF NOT EXISTS, de modo que
--   Pablo y Alonso puedan otorgar a los mismos roles los privilegios de sus objetos.
-- La clave de las cuentas es una clave de DEMOSTRACIÓN local; cámbiela antes de usarla
--   en otro ambiente (variable CLAVE_DEMO).
-- =====================================================================

SET DEFINE ON
DEFINE clave_demo = Rutas_App_2026
SET ECHO OFF
SET FEEDBACK ON

-- ---------- 1. Roles ----------
CREATE ROLE IF NOT EXISTS rol_visitante;
CREATE ROLE IF NOT EXISTS rol_institucion;
CREATE ROLE IF NOT EXISTS rol_ente_turismo;

-- ---------- 2. Privilegio de sistema ----------
GRANT CREATE SESSION TO rol_visitante, rol_institucion, rol_ente_turismo;

-- ---------- 3. Privilegios de objeto: consulta (los tres roles) ----------
GRANT SELECT ON rutas.estado              TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.municipio           TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.parroquia           TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.categoria           TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.hito                TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.hito_horario_visita TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.clasifica           TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.evento              TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.anclaje_de_ra       TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.evaluacion          TO rol_visitante, rol_institucion, rol_ente_turismo;

-- El visitante escribe sus propias evaluaciones (la validación de que el visitante
-- exista la hace la clave foránea hacia VISITANTE, creada en el script 90).
GRANT INSERT ON rutas.evaluacion          TO rol_visitante;

-- ---------- 4. Privilegios de objeto: custodia y auditoría ----------
GRANT SELECT ON rutas.custodia            TO rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.v_b1_violaciones    TO rol_institucion, rol_ente_turismo;

-- ---------- 5. Privilegios de objeto: gestión patrimonial (solo ROL_INSTITUCION) ----------
GRANT EXECUTE ON rutas.pkg_hito           TO rol_institucion;
GRANT INSERT, UPDATE, DELETE ON rutas.evento        TO rol_institucion;
GRANT INSERT, UPDATE, DELETE ON rutas.anclaje_de_ra TO rol_institucion;
GRANT INSERT, DELETE         ON rutas.custodia      TO rol_institucion;
-- Solo estas columnas del hito se pueden cambiar con UPDATE directo:
GRANT UPDATE (estado_operativo, latitud, longitud, elevacion) ON rutas.hito TO rol_institucion;

-- ---------- 6. Cuentas de la aplicación ----------
DROP USER IF EXISTS app_visitante   CASCADE;
DROP USER IF EXISTS app_institucion CASCADE;
DROP USER IF EXISTS app_ente        CASCADE;

CREATE USER app_visitante   IDENTIFIED BY "&clave_demo";
CREATE USER app_institucion IDENTIFIED BY "&clave_demo";
CREATE USER app_ente        IDENTIFIED BY "&clave_demo";

GRANT rol_visitante     TO app_visitante;
GRANT rol_institucion   TO app_institucion;
GRANT rol_ente_turismo  TO app_ente;

-- ---------- 7. Resumen de lo otorgado ----------
COLUMN rol        FORMAT A20
COLUMN cuenta     FORMAT A16
COLUMN privilegios FORMAT 999
SET LINESIZE 100
SET PAGESIZE 50

PROMPT
PROMPT === Cuentas y el rol que tiene cada una ===
SELECT grantee AS cuenta, granted_role AS rol
  FROM dba_role_privs
 WHERE grantee IN ('APP_VISITANTE','APP_INSTITUCION','APP_ENTE')
 ORDER BY grantee;

PROMPT
PROMPT === Privilegios de objeto otorgados por rol (esquema RUTAS) ===
SELECT grantee AS rol, COUNT(*) AS privilegios
  FROM dba_tab_privs
 WHERE owner = 'RUTAS' AND grantee IN ('ROL_VISITANTE','ROL_INSTITUCION','ROL_ENTE_TURISMO')
 GROUP BY grantee
 ORDER BY grantee;
